# archminimal-setup

One command to set up the whole archminimal environment on a fresh Arch Linux machine (and the shell and
editor parts on macOS). It clones the component repos and runs each one's own installer in the right order.

| Repo | What it sets up | Arch | macOS |
|---|---|---|---|
| [`zsh`](https://github.com/NobodyOne04/zsh) | fast zsh with p10k prompt, fzf, devops helpers | ✓ | ✓ |
| [`tmux`](https://github.com/NobodyOne04/tmux) | tmux: Alt-key navigation shared with nvim, project sessions, popups, sessions that survive reboots | ✓ | ✓ |
| [`nvim`](https://github.com/NobodyOne04/nvim) | Neovim: LSP, treesitter, telescope, completion, Copilot | ✓ | ✓ |
| [`archminimal-hypr`](https://github.com/NobodyOne04/archminimal-hypr) | Hyprland desktop: bar, launcher, lock, idle, kitty | ✓ | |
| [`archminimal-greeter`](https://github.com/NobodyOne04/archminimal-greeter) | login screen: greetd + Quickshell greeter (no SDDM) | ✓ | |
| [`archminimal-browser`](https://github.com/NobodyOne04/archminimal-browser) (private) | hardened Firefox: locked policies, strict sandbox (only profile and Downloads, no LAN, no sound) | ✓ | |
| [`archminimal-security`](https://github.com/NobodyOne04/archminimal-security) | hardening: firewall, DNS over TLS, NTS time, kernel and boot settings, locked root, audit log | ✓ | |

Plus the toolchains, installed by `bin/setup` itself:

| Step | What it installs | Arch | macOS |
|---|---|---|---|
| `python` | Python + [uv](https://docs.astral.sh/uv/) (projects, venvs, CLI tools, other Python versions) | pacman | brew |
| `go` | Go (`GOPATH` is `~/go`; `~/go/bin` is on PATH via the zsh repo) | pacman | brew |
| `claude` | [Claude Code](https://code.claude.com/docs/en/setup) CLI, official installer, updates itself | ✓ | ✓ |
| `agents` | the agent repos [`claude`](https://github.com/NobodyOne04/claude), [`codex`](https://github.com/NobodyOne04/codex) and [`zero-g`](https://github.com/NobodyOne04/zero-g) in `~/.agents` (ADR-0015; `AGENTS_DIR=...` to change), each installed: plugins, Codex skills, agy plugin (if agy is installed). Moves them from `~/projects` | ✓ | ✓ |
| `ai-memory` | long-term memory for the agents (ADR-0016): the pinned [ai-memory](https://github.com/akitaonrails/ai-memory) release (checksum-verified) in `~/.local/bin`, its systemd user service, and hooks, MCP and skills for Claude Code, Codex and agy, whichever are installed (run it again after installing one). Codex reaches it through `ai-memory mcp-bridge`, which reads the token file. macOS: Homebrew's, set up by hand | ✓ | |

## Fresh Arch install

From a TTY on a freshly installed Arch (with a user that has sudo):

```bash
sudo pacman -S --needed git make openssh
# the repos are private: give this machine a GitHub SSH key
ssh-keygen -t ed25519 && cat ~/.ssh/id_ed25519.pub   # add it at https://github.com/settings/ssh/new

# the repos live in /opt/archminimal, outside home: root owns them and only root changes them,
# readable by you, closed to other users (ADR-0013). Setup is public, so root fetches it over HTTPS.
sudo install -d -m 0750 -o root -g "$(id -gn)" /opt/archminimal
sudo sh -c 'umask 022 && git clone https://github.com/NobodyOne04/archminimal-setup.git /opt/archminimal/archminimal-setup'
cd /opt/archminimal/archminimal-setup
make doctor     # checks tools and GitHub access, shows the plan
make all        # snapshot of /, base packages, git identity + ssh-agent, repos, zsh, python, go, nvim, claude, desktop, login screen, remove SDDM
reboot          # the archminimal login screen starts Hyprland
```

`make all` asks for your sudo password and confirms each pacman install. Add `DRY_RUN=1` to any target to see
every command without running it, e.g. `make all DRY_RUN=1`.

## Moving from ~/projects

Machines set up before the repos moved to `/opt/archminimal` (ADR-0007): from a TTY (or restart the bar after),

```bash
cd ~/projects/archminimal-setup && git pull && make migrate   # macOS: this is all
```

On Arch, `make migrate` needs setup from before ADR-0013, then root takes its repos over:

```bash
cd ~/projects/archminimal-setup && git pull && git checkout ADR-0012 && make migrate
git -C /opt/archminimal/archminimal-setup switch main && git -C /opt/archminimal/archminimal-setup pull --ff-only
make -C /opt/archminimal/archminimal-setup repos
```

It moves every clone (uncommitted work included), relinks the configs in home and moves this repo last. On
macOS `~/projects` is then left to delete; on Arch keep it: `make repos` puts your working copies of root's repos
there (local changes and stashes included). Then it moves the plugins zsh, tmux and nvim downloaded (`~/.local/share/{zinit,tmux,nvim}`)
to `/opt/archminimal/plugins` (ADR-0010); pull the repos first (`make update`) so they look there.

## Everyday

| Command | What |
|---|---|
| `make status` | each repo's branch, unpushed or uncommitted work, whether its links are in place; the security baseline's check summary (Arch); the browser's check summary (Arch); tool versions |
| `make update` | root pulls every repo (fast-forward only, back to `main` after a `try`), then plugins are updated as you; says when the security baseline or the browser changed (a pull never installs either) |
| `make try REPO=… BRANCH=…` | Arch: root fetches a pushed branch into its checkout and installs that part, to test it before merging; `make update` goes back to `main` |
| `make check` | run each repo's own checks (zsh startup, nvim startup, Hyprland, greeter, browser and security lint); fails if a repo isn't cloned |
| `make browser` | (re)install the hardened browser: asks first, then its deps, install and check |
| `make security` | (re)apply the security baseline: asks first, runs its installer and check; reboot after |
| `make zsh` / `tmux` / `python` / `go` / `nvim` / `claude` / `desktop` | (re)install one part |
| `make snapshot` | read-only btrfs snapshot of `/` without `/home`, in `snapshots/` at the top of the filesystem (`LABEL=name` to tag it) |
| `make remove-sddm` | from a terminal in the desktop the new login screen started: snapshot `/`, then remove SDDM completely (packages, config, state, logs, the `sddm` user, `~/.local/share/sddm`) |
| `make git` | set the git name/email in `~/.gitconfig` and the ssh-agent (not `git config --global`: that writes into the zsh repo) |
| `make ssh-key` | create a key if missing and show where to add it |
| `make packages` | macOS: install everything in the `Brewfile` |
| `make packages-check` / `packages-clean` | macOS: list / remove packages that are installed but not in the `Brewfile` |

## Changing a repo (Arch)

`archminimal-setup`, `-hypr`, `-greeter`, `-browser` and `-security` in `/opt/archminimal` are root's (ADR-0013):
setup runs `sudo make` in them, so nothing running as you may be able to change them. `zsh`, `tmux` and `nvim`
are yours, in `~/.local/src` (ADR-0014; `USER_SRC=...` to change): edit them in place as before. On a machine
from before, `make repos` copies them there (local changes included), relinks them and removes the old ones from
`/opt/archminimal`; restart the shell after. For root's repos, edit your own clone, on any machine:

- `git clone git@github.com:NobodyOne04/<repo>.git ~/projects/<repo>`, edit, commit, push, PR, merge; then
  `make update` brings it to `/opt/archminimal`.
- Hyprland and kitty config live: `make install` in your clone of `archminimal-hypr` points the links at it;
  `make desktop` points them back.
- Root parts (browser, login screen, security, camera switch, setup itself) before merging: push the branch,
  then `make try REPO=archminimal-browser BRANCH=bug/x`; `make update` goes back to `main`.
- Machines set up before ADR-0013: `make repos` once (from a machine you trust) moves your checkouts of
  root's repos to `~/projects` as working copies, local changes included, and root clones fresh ones in
  their place. It stops before changing anything if `/opt/archminimal` holds other things.
- Machines from before ADR-0007 (repos in `~/projects`): see [Moving from ~/projects](#moving-from-projects).
- Root installs are safest from a root login on a text console (Ctrl+Alt+F3), e.g.
  `make -C /opt/archminimal/archminimal-browser install` or `make -C /opt/archminimal/archminimal-hypr privacy`.
  Malware running as you could fake `sudo` in your shell; that console has no shell of yours. Never run
  zsh, tmux or nvim targets as root: those repos are yours.

## How it works

- `bin/setup` does the work; the Makefile only forwards to it (`./bin/setup --help` lists the commands).
- Plugins (zinit, tpm, lazy.nvim, mason, treesitter parsers) live in `/opt/archminimal/plugins` too, so wiping
  home costs no download.
- Repos live in `/opt/archminimal` (`PROJECTS=...` to change), outside home: everything in home is a link into it
  or a rebuildable cache, so home can be wiped and `make all` puts it back. On Linux `zsh`, `tmux` and `nvim` are
  the exception, in `~/.local/src` (ADR-0014): wiping home deletes them, so push before. An existing clone is found by its `origin` URL, so a repo
  cloned under another folder name is reused, never cloned twice.
- Every component installs through its own `Makefile`, so each repo also works on its own.
- Nothing is overwritten: the component installers move existing configs to `*.bak-<date>` and can restore them
  (`make -C /opt/archminimal/zsh unlink`, `make -C /opt/archminimal/nvim unlink` (on Linux `~/.local/src/…`), `make -C /opt/archminimal/archminimal-hypr uninstall`,
  `sudo make -C /opt/archminimal/archminimal-greeter revert`).
- Credentials never go into these repos. The zsh installer moves any keys found in an old `~/.zshrc` into
  `~/.config/zsh/secrets.zsh` (mode 600); add new ones with `secret-add NAME`.

## Order of `make all`

1. **doctor**: git, make, curl, ssh, GitHub access, where each repo will live
   **snapshot**: read-only btrfs snapshot of `/` without `/home` (`snapshots/root-<date>-pre-setup-all`); skipped when `/` is not btrfs; installs `btrfs-progs` first if missing
2. **base**: `pacman -Syu --needed git make base-devel openssh curl`, plus CPU microcode (`intel-ucode` or
   `amd-ucode`) and, with Intel graphics, `linux-firmware-intel intel-media-driver vulkan-intel sof-firmware`
   (GPU firmware, video decoding, Vulkan, and the audio DSP firmware Intel laptops need for speakers and mic)
   **git**: your name and email in `~/.gitconfig` (asks, or `GIT_NAME=… GIT_EMAIL=…`); on Linux the systemd
   `ssh-agent.socket` plus an `AddKeysToAgent` / `IdentityAgent` block in `~/.ssh/config`, so a key's
   passphrase is asked once per login
3. **repos**: clone or fast-forward `zsh`, `tmux`, `nvim`, `archminimal-hypr`, `archminimal-greeter`, `archminimal-browser`, `archminimal-security` (a clone made
   before a repo was renamed is found under its old name and pointed at the new one)
4. **zsh**: tools, link `~/.zshrc`, make zsh the login shell
   **tmux**: tools, link `~/.config/tmux`, plugins
5. **python**: `pacman -S --needed python uv`
6. **go**: `pacman -S --needed go` (before nvim: its language servers such as gopls are built with it)
7. **nvim**: tools, link `~/.config/nvim`, plugins at locked versions, language servers
8. **claude**: Claude Code via Anthropic's installer into `~/.local/bin/claude`; skipped if already installed.
   It updates itself; run `claude` in a project folder and log in in the browser the first time
9. **desktop**: Hyprland packages, Bluetooth and power-profile services, config links; asks whether to install the camera kill
   switch (`make privacy`: a root helper + polkit rule; `make update` warns when it is out of date)
10. **browser**: asks, then the hardened browser's deps, install and check: `firefox` becomes a sandboxed
   wrapper (only `~/.mozilla` and `~/Downloads`, internet but no LAN, no sound, camera or screen sharing;
   `/usr/lib/firefox/firefox` for a one-off unsandboxed start). Run by `make all` only once that repo is on
   `main`; undo: `sudo make -C /opt/archminimal/archminimal-browser uninstall`
11. **greeter**: greetd + the Quickshell login screen. It takes over from whatever display manager is active
   (archinstall's Hyprland profile installs SDDM) and records it, so `sudo make -C /opt/archminimal/archminimal-greeter revert`
   can undo it.
12. **remove-sddm**: on the first run it only says to reboot and log in through the new screen; SDDM stays as
   the way back until then. Run `make remove-sddm` from a terminal in the Hyprland session greetd started: it
   lists what is left of SDDM and, once you confirm, removes it completely (packages and their
   cached downloads, config, state, logs, the `sddm` user); the snapshot from step 1 is the way back. Nothing to do on a machine without SDDM
13. **security**: asks, then the hardening baseline's own installer (firewall, DNS over TLS, NTS time, HTTPS mirrors,
   kernel and boot settings, mounts, PAM, locked root, audit) and its check; reboot for the boot parameters.
   Run by `make all` only once that repo is on `main` with its ADR 0001 accepted; undo: its README, "If something breaks"

## License

Apache License 2.0. See [LICENSE](LICENSE).
