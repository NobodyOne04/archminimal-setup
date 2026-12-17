# archminimal-setup

Formerly `linux_setup` (renamed on GitHub; old URLs redirect).

One command to set up the archminimal environment: clones the component repos (`zsh`, `tmux`, `nvim`,
`archminimal-hypr`, `archminimal-greeter`, `archminimal-browser`, `archminimal-security`) into `/opt/archminimal` (ADR-0007: outside home; on Linux root owns and fetches them, ADR-0013; on Linux zsh, tmux, nvim go to `~/.local/src`, ADR-0014) and runs each one's own installer in order. Arch for
everything, macOS for the shell and editor parts. What each step does: `README.md`.

## Commands
- `make <step>` calls `bin/setup <step>`; `DRY_RUN=1 make <step>` (or `bin/setup --dry-run <step>`) prints the
  commands without running them. Safe on macOS: `DRY_RUN=1 make doctor`, `make status`.
- `make migrate`: moves clones from `~/projects` and relinks; only for machines set up before ADR-0007.
- `make check` runs every cloned repo's own check/lint. `bash -n bin/setup` for syntax.

## Layout
- `bin/setup`: all logic. `REPOS=(…)` is the repo list; `repo_dir` finds a clone anywhere in `$PROJECTS` (on Linux
  `$USER_SRC` for `TOOL_REPOS`) by
  its origin URL (or a pre-rename name from `old_name`, which `setup repos` then re-points); `refuse_foreign` stops on another repo's checkout at the fallback
  `$PROJECTS/<name>`; one `cmd_<step>` function per step.
- `Makefile`: thin wrappers with help text. `Brewfile`: macOS packages.
- `etc/github_known_hosts`: GitHub's SSH host keys, pinned for root's git (`rgit`). Refresh from
  `gh api meta -q '.ssh_keys[]'` if GitHub rotates them.
- `test/root-owned-checkouts.sh`: `make test-container` (Docker): the ADR-0013 move, `try`, back to main.
  `test/agent-repos.sh`: the same target, ADR-0015's `setup agents` with stand-ins for Claude Code and agy.
  `test/ai-memory.sh`: the same target in an Arch container, ADR-0016's `setup ai-memory` (stand-in agents,
  server started by hand: `AI_MEMORY_SERVICE=0`).
- ai-memory (ADR-0016, Arch): `AI_MEMORY_VERSION` and `AI_MEMORY_SHA256_<arch>` pin the release; a bump changes
  all three. Binary `~/.local/bin/ai-memory`, hook bundle in the data folder; `codex_use_bridge` rewrites only
  the connection keys of Codex's `[mcp_servers.ai-memory]` (never `codex mcp add`: it drops the approvals).
- `AGENT_REPOS` (`claude`, `codex`, `zero-g`) live in `$AGENTS_DIR` (`~/.agents`, both OSes; ADR-0015), apart
  from `REPOS`: `agent_dir` finds them, `cmd_agents` moves, clones and installs them. `~/.agents/skills` is
  agy's and ai-memory's: never touched.
- `docs/adr/`: decision records (`NNNN-*.adr`, index `README.md`); read the one for a decision before changing it.

## Conventions
- This script runs `sudo`, `pacman`, `systemctl` and changes the login manager on a fresh machine: every
  command goes through `run` (so `--dry-run` shows it) and anything destructive through `confirm`.
- Each component repo owns its install logic; this repo only orders and calls it. A renamed or new component
  repo means updating `REPOS`, its `cmd_*`, `cmd_status`, `cmd_check` and the README table together; a
  GitHub rename (history kept) also gets an `old_name` entry. A copy into a fresh repo (like
  `sddm-login` → `archminimal-greeter`) must not: its history is unrelated, so pulling would fail.
- Linux (ADR-0013): `ROOT_REPOS` (setup, hypr, greeter, browser, security) are root's: git that writes in
  them runs as root through `rgit` (never the user's `git`), and steps that use one need it and setup itself
  root's alone (`root_tree_ok` in `require_repo`). zsh, tmux, nvim are the user's, in `$USER_SRC` (`user_pull`;
  ADR-0014): root never writes there, it only removes old copies from its own `$PROJECTS`. `drop_sudo`
  before any step that runs the user's own code (plugins, installers). Read-only git as the user is fine
  (`safe.directory`). Test changes to this with `make test-container`.
- Public repo: no machine names, keys or personal paths beyond `/opt/archminimal`.
- Changes go through `github-flow` (squash only).
