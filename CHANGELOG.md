# Changelog

## Unreleased

### Changed
- On Linux zsh, tmux and nvim live in `~/.local/src` (ADR-0014): `make repos` copies them there with local changes, relinks them and removes the old ones from `/opt/archminimal`

### Fixed
- `PROJECTS` must be a plain path below a top folder: `/opt/`, `//opt` or `/opt/..` no longer pass as one (ADR-0013)

### Added
- `setup ai-memory` (Arch): the pinned ai-memory release for the user, its user service, and Claude Code, Codex and agy wired to it (ADR-0016)
- `setup agents` (ADR-0015): claude, codex and zero-g live in `~/.agents` on every machine, moved from `~/projects` with local changes, and each is installed (Claude plugins, Codex skills, agy plugin); `status`, `update` and `check` cover them
- Root runs code only from root-owned checkouts (ADR-0013): on Linux root owns and fetches setup, hypr, greeter, browser and security in `/opt/archminimal` with GitHub's host keys pinned, your checkouts of them become working copies in `~/projects` (zsh, tmux, nvim stay yours), `make try` installs a pushed branch, no sudo left open for plugin code

### Fixed
- Security review: a `GIT_BASE` with a password or token is refused instead of printed and saved; `make migrate` removes only the old links into the repos it moved (or left dangling), so other projects keep theirs; an interrupted `make snapshot` no longer leaves a writable copy of `/home`; dry runs stay offline; `make update` also notices a changed camera polkit action or rule; CI pins `actions/checkout` to a commit and keeps no token
- Fresh install (Codex audit): `make all` no longer stops at the snapshot when `btrfs-progs` is missing; base installs CPU microcode and Intel GPU and audio firmware; SDDM is removed only from a desktop the new login screen started; a checkout of another repo (host, owner and name checked) is refused; a failed pull stops the run; rollback steps are right for a top-level `/` and a `/home` folder; `make check` fails when a repo is missing
- Security: a repo is found by owner and name in its origin, not name alone, and a step that runs `sudo make` refuses a repo or `$PROJECTS` folder not owned by you (Codex audit)

### Added
- `archminimal-browser` is a component: `make browser` installs the hardened, sandboxed Firefox after asking, `make all` runs it after the desktop once that repo is on `main`; `status`, `update` and `check` cover it
- `archminimal-security` is a component: `make security` applies the hardening baseline after asking, `make all` runs it last once that repo is reviewed; `status` shows its check summary, `update` says when it changed, `check` lints it
- Plugins live in `/opt/archminimal/plugins`, outside home; `make migrate` moves the ones already downloaded
- `make git` (also in `make all`, after base): git name/email in `~/.gitconfig`; on Linux the ssh-agent socket
  and `~/.ssh/config` lines so a key's passphrase is asked once per login
- `make snapshot`: read-only btrfs snapshot of `/` without `/home`, beside the root subvolume in `snapshots/`
- `make remove-sddm`: snapshots `/`, then removes SDDM completely: packages and their cached downloads,
  config, state, logs, the `sddm` user and group, `~/.local/share/sddm`
- `make all` takes a btrfs snapshot of `/` first (when `/` is btrfs) and ends with `remove-sddm`
- Repos live in `/opt/archminimal`, outside home, so home can be wiped and relinked; `make migrate` moves an existing `~/projects` setup
- Decision records in `docs/adr/`: six ADRs for the repo's existing decisions

### Changed
- Desktop step asks to install the camera kill switch (`make privacy`); `make update` warns when it is out of date
- Renamed `linux_setup` → `archminimal-setup`, and the desktop repo `hyprland` → `archminimal-hypr` (both renamed
  on GitHub: history kept, old URLs redirect). `setup repos` finds an old `hyprland` clone and points its origin
  at `archminimal-hypr`; the folder name doesn't matter
- The login screen repo is `archminimal-greeter` (was `sddm-login`, now deleted): `setup repos` clones it,
  `greeter`, `status` and `check` use it. On a machine that still has `~/projects/sddm-login`, run `setup repos`
  to clone the new one; the old folder can then be removed (installed files have the same names)
- Apache-2.0 license: LICENSE file, linked from the README
