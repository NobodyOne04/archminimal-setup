# archminimal-setup — run `make help`. Every target calls bin/setup; add
# DRY_RUN=1 to see the commands without running them.

SETUP := ./bin/setup $(if $(DRY_RUN),--dry-run) $(if $(YES),--yes)
.DEFAULT_GOAL := help
.PHONY: help all tmux doctor base git packages packages-check packages-clean repos zsh python go nvim claude agents ai-memory desktop greeter browser security status update try check ssh-key migrate snapshot remove-sddm test-container

help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"} /^[a-zA-Z_-]+:.*##/ {printf "  \033[36m%-8s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

all: ## Everything: doctor, btrfs snapshot, base, git, repos, zsh, tmux, python, go, nvim, claude, agents, desktop, browser (asks), login screen, remove SDDM, security (asks)
	@$(SETUP) all
doctor: ## Check system, tools and GitHub access; show the plan
	@$(SETUP) doctor
base: ## Base packages (git, make, base-devel, openssh)
	@$(SETUP) base
git: ## Git name/email in ~/.gitconfig (GIT_NAME=, GIT_EMAIL= or asks); ssh-agent: passphrase once per login
	@GIT_NAME="$(GIT_NAME)" GIT_EMAIL="$(GIT_EMAIL)" $(SETUP) git
packages: ## macOS: install everything in the Brewfile
	@$(SETUP) packages
packages-check: ## macOS: list packages installed but not in the Brewfile
	@$(SETUP) packages-check
packages-clean: ## macOS: uninstall packages not in the Brewfile (asks first)
	@$(SETUP) packages-clean
repos: ## Clone missing repos into /opt/archminimal, fast-forward the rest (Linux: root owns them, ADR-0013)
	@$(SETUP) repos
try: export REPO := $(REPO)
try: export BRANCH := $(BRANCH)
try: ## Linux: install a pushed branch before merging: make try REPO=archminimal-browser BRANCH=bug/x
	@$(SETUP) try "$$REPO" "$$BRANCH"
zsh: ## Shell: tools, ~/.zshrc link, login shell
	@$(SETUP) zsh
tmux: ## tmux: tools, ~/.config/tmux link, plugins
	@$(SETUP) tmux
python: ## Python + uv (projects, venvs, CLI tools)
	@$(SETUP) python
go: ## Go toolchain (GOPATH ~/go, ~/go/bin on PATH)
	@$(SETUP) go
nvim: ## Editor: tools, ~/.config/nvim link, plugins, language servers
	@$(SETUP) nvim
claude: ## Claude Code CLI (official installer, updates itself)
	@$(SETUP) claude
agents: ## Agent repos: claude, codex, zero-g in ~/.agents, each installed (moves them from ~/projects)
	@$(SETUP) agents
ai-memory: ## Long-term memory for Claude Code, Codex and agy: pinned release, user service (Arch)
	@$(SETUP) ai-memory
desktop: ## Hyprland desktop: bar, launcher, lock, kitty (Arch)
	@$(SETUP) desktop
greeter: ## Login screen only: greetd + Quickshell, replaces SDDM/any display manager (Arch)
	@$(SETUP) greeter
browser: ## Hardened Firefox: locked policies, strict sandbox; asks first (Arch)
	@$(SETUP) browser

security: ## Security baseline: firewall, encrypted DNS, kernel, locked root, audit; asks first (Arch)
	@$(SETUP) security
status: ## Branch, local changes and links for every repo; tool versions
	@$(SETUP) status
update: ## Pull every repo and update plugins
	@$(SETUP) update
check: ## Run each repo's own checks
	@$(SETUP) check
ssh-key: ## Create an SSH key and show how to add it to GitHub
	@$(SETUP) ssh-key
snapshot: ## Read-only btrfs snapshot of / without /home (LABEL=name to tag it)
	@$(SETUP) snapshot $(LABEL)
remove-sddm: ## Snapshot /, then wipe SDDM: packages, config, state, user (Arch)
	@$(SETUP) remove-sddm
migrate: ## Move clones from ~/projects and downloaded plugins out of home, relink everything
	@$(SETUP) migrate
test-container: ## Mac/Linux with Docker: ADR-0013's root-owned checkouts, ADR-0015's agent repos (Debian), ADR-0016's ai-memory (Arch)
	$(if $(DRY_RUN),@echo would run: )docker run --rm -v "$(CURDIR)":/src:ro debian:trixie /src/test/root-owned-checkouts.sh
	$(if $(DRY_RUN),@echo would run: )docker run --rm -v "$(CURDIR)":/src:ro debian:trixie /src/test/agent-repos.sh
	$(if $(DRY_RUN),@echo would run: )docker run --rm -v "$(CURDIR)":/src:ro archlinux:latest bash /src/test/ai-memory.sh
