#!/bin/bash
# ADR-0015 in a Debian container (make test-container): setup agents moves claude, codex and zero-g
# from ~/projects to ~/.agents (local changes kept), clones a missing one, re-points the claude
# marketplace and runs each repo's install; ~/.agents/skills stays as it was.
set -u
fail=0; bad() { echo "TEST FAIL: $*"; fail=1; }
apt-get update -qq >/dev/null && apt-get install -y -qq git sudo make >/dev/null 2>&1
useradd -m -s /bin/bash u && echo 'u ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/u
mkdir -p /srv/git
# "GitHub": each agent repo's installs only leave marks
for r in claude codex zero-g; do
  git init -q -b main /tmp/w/$r
  printf 'plugins install check:\n\ttouch /tmp/ran-%s-$@\n' "$r" > /tmp/w/$r/Makefile
  git -C /tmp/w/$r add Makefile && git -C /tmp/w/$r -c user.name=t -c user.email=t@t commit -qm init
  git clone -q --bare /tmp/w/$r /srv/git/$r.git
done
cp -r /src /tmp/setup
su u -c "git config --global --add safe.directory '/srv/git/*'"   # the test's "GitHub" is root's
# stand-ins: Claude Code (marketplace list shows the old folder) and agy
mkdir -p /home/u/.local/bin
cat > /home/u/.local/bin/claude <<'S'
#!/bin/sh
case "$*" in
  --version) echo "2.0.0 (Claude Code)" ;;
  "plugin marketplace list") echo "  nobodyone  Source: Folder (/home/u/projects/claude)" ;;
  "plugin marketplace remove nobodyone") touch /tmp/removed-marketplace ;;
esac
S
printf '#!/bin/sh\nexit 0\n' > /home/u/.local/bin/agy
chmod 755 /home/u/.local/bin/claude /home/u/.local/bin/agy
# before: claude and codex in ~/projects (claude with a local change), zero-g nowhere,
# and agy's own ~/.agents/skills
su u -c 'mkdir -p ~/projects ~/.agents/skills/theirs && git clone -q /srv/git/claude.git ~/projects/claude &&
  git clone -q /srv/git/codex.git ~/projects/codex && echo mine > ~/projects/claude/local.txt'
chown -R u:u /home/u
run() { su u -c "PATH=/home/u/.local/bin:\$PATH GIT_BASE=/srv/git /tmp/setup/bin/setup --yes $*" 2>&1; }

echo "=== agents: move, clone, install"
out=$(run agents) || { echo "$out"; bad "agents failed"; }
for r in claude codex zero-g; do
  [ -d /home/u/.agents/$r/.git ] && [ "$(stat -c %U /home/u/.agents/$r)" = u ] || bad "$r not u's in ~/.agents"
  [ ! -e /home/u/projects/$r ] || bad "$r still in ~/projects"
done
[ -f /home/u/.agents/claude/local.txt ] || bad "claude's local change lost"
[ -d /home/u/.agents/skills/theirs ] || bad "~/.agents/skills touched"
[ -e /tmp/removed-marketplace ] || bad "old marketplace not dropped"
for m in claude-plugins codex-install zero-g-install; do [ -e /tmp/ran-$m ] || bad "$m did not run"; done
grep -q 'restart Claude Code' <<<"$out" || bad "no restart hint"

echo "=== again: nothing to move, still installs"
rm -f /tmp/ran-* /tmp/removed-marketplace
out=$(run agents) || { echo "$out"; bad "second run failed"; }
[ ! -e /tmp/removed-marketplace ] || bad "marketplace dropped again"
[ -e /tmp/ran-claude-plugins ] || bad "second run did not install"

echo "=== a repo in both places is refused, nothing changed"
su u -c 'git clone -q /srv/git/codex.git ~/projects/codex'
out=$(run agents)
if grep -q 'codex is in both' <<<"$out" && [ -d /home/u/projects/codex ] && [ -d /home/u/.agents/codex/.git ]; then echo "ok: refused"
else echo "$out"; bad "codex in both places was not refused"; fi
rm -rf /home/u/projects/codex

echo "=== status and check list them"
out=$(run status); grep -q 'zero-g' <<<"$out" || { echo "$out"; bad "status doesn't list zero-g"; }
rm -f /tmp/ran-*; run check >/dev/null
for r in claude codex zero-g; do [ -e /tmp/ran-$r-check ] || bad "check did not run $r's"; done

if [ $fail = 0 ]; then echo "agents test: ok"; else echo "agents test: FAIL"; exit 1; fi
