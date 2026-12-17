# Architecture Decision Records

Decisions behind this repo. Format and statuses: [0001](0001-record-decisions-as-adr-files.adr).

| # | Decision | Status |
|---|---|---|
| [0001](0001-record-decisions-as-adr-files.adr) | Record architecture decisions as .adr files | Accepted |
| [0002](0002-one-entry-point-component-repos-own-their-install.adr) | One entry point; each component repo owns its installer | Accepted |
| [0003](0003-find-clones-by-origin-url.adr) | Find existing clones by origin URL; follow GitHub renames | Accepted |
| [0004](0004-every-command-through-run-and-confirm.adr) | Every command goes through run (dry-run) and confirm | Accepted |
| [0005](0005-brewfile-for-macos-packages.adr) | macOS packages declared in a commented Brewfile | Accepted |
| [0006](0006-claude-code-via-official-installer.adr) | Claude Code through Anthropic's own installer | Accepted |
| [0007](0007-repos-live-in-opt-archminimal.adr) | The repos live in /opt/archminimal; home only holds links | Accepted |
| [0008](0008-btrfs-snapshot-before-system-changes.adr) | Btrfs snapshot of / (without home) before destructive system changes | Accepted |
| [0009](0009-git-identity-and-ssh-agent.adr) | Git identity in ~/.gitconfig; ssh-agent through systemd and ~/.ssh/config | Accepted |
| [0010](0010-plugins-live-in-opt-archminimal.adr) | Plugins live in /opt/archminimal/plugins, set in each tool's config | Accepted |
| [0011](0011-security-baseline-as-a-component.adr) | The security baseline is a component, applied by its own step | Accepted |
| [0012](0012-hardened-browser-as-a-component.adr) | The hardened browser is a component, installed by its own step | Accepted |
| [0013](0013-root-runs-only-root-owned-checkouts.adr) | Root runs code only from root-owned checkouts | Accepted |
| [0015](0015-agent-repos-in-dot-agents.adr) | The AI agent repos live in ~/.agents, cloned and installed by setup | Accepted |
| [0014](0014-user-repos-in-local-src.adr) | On Linux, the tool repos live in ~/.local/src | Accepted |
| [0016](0016-ai-memory-on-arch.adr) | On Arch, setup installs ai-memory and wires Claude Code, Codex and agy to it | Accepted |
