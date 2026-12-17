#!/bin/bash
# ADR-0013 in a Debian container (make test-container): a user-owned /opt/archminimal becomes root's;
# the user's checkouts of root's repos move to ~/projects, zsh, tmux, nvim to ~/.local/src (ADR-0014);
# try and back to main.
set -u
fail=0; bad() { echo "TEST FAIL: $*"; fail=1; }
apt-get update -qq >/dev/null && apt-get install -y -qq git sudo openssh-client make diffutils >/dev/null 2>&1
useradd -m -s /bin/bash u && echo 'u ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/u
ROOT_REPOS="archminimal-hypr archminimal-greeter archminimal-browser archminimal-security archminimal-setup"
# "GitHub": bare repos, one commit each; setup's from the source under test
mkdir -p /srv/git
for r in zsh tmux nvim archminimal-hypr archminimal-greeter archminimal-browser archminimal-security; do
  git init -q -b main /tmp/w/$r && git -C /tmp/w/$r -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  git clone -q --bare /tmp/w/$r /srv/git/$r.git
done
cp -r /src /tmp/w/archminimal-setup && cd /tmp/w/archminimal-setup && rm -rf .git && git init -q -b main && git add -A && git -c user.name=t -c user.email=t@t commit -qm setup && cd /
git clone -q --bare /tmp/w/archminimal-setup /srv/git/archminimal-setup.git
# hypr gets a branch to try, whose steps only leave marks (make expands $@, not this shell)
# shellcheck disable=SC2016
printf 'deps install privacy:\n\ttouch /tmp/tried-$@\n' > /tmp/w/archminimal-hypr/Makefile
git -C /tmp/w/archminimal-hypr add Makefile && git -C /tmp/w/archminimal-hypr -c user.name=t -c user.email=t@t commit -qm try
git -C /srv/git/archminimal-hypr.git fetch -q /tmp/w/archminimal-hypr main:feature/y
# a branch with a symlink, which root's checkouts never hold
git -C /tmp/w/archminimal-hypr switch -q -c with-link && ln -s /home/u/x /tmp/w/archminimal-hypr/link &&
  git -C /tmp/w/archminimal-hypr add link && git -C /tmp/w/archminimal-hypr -c user.name=t -c user.email=t@t commit -qm link &&
  git -C /srv/git/archminimal-hypr.git fetch -q /tmp/w/archminimal-hypr with-link:feature/link
# zsh's link step, which setup runs again after moving it (ADR-0014)
printf 'link:\n\ttouch /tmp/linked-zsh\n' > /tmp/w/zsh/Makefile
git -C /tmp/w/zsh add Makefile && git -C /tmp/w/zsh -c user.name=t -c user.email=t@t commit -qm link
git -C /srv/git/zsh.git fetch -q /tmp/w/zsh main:main
# greeter's status, which setup status calls on Arch
printf 'status:\n\t@echo greeter status\n' > /tmp/w/archminimal-greeter/Makefile
git -C /tmp/w/archminimal-greeter add Makefile && git -C /tmp/w/archminimal-greeter -c user.name=t -c user.email=t@t commit -qm status
git -C /srv/git/archminimal-greeter.git fetch -q /tmp/w/archminimal-greeter main:main
su u -c "git config --global --add safe.directory '/srv/git/*'"   # the test's "GitHub" is root's
E='GIT_BASE=/srv/git PROJECTS=/opt/archminimal'
printf '#!/bin/sh
exit 0
' > /usr/local/bin/pacman && chmod 755 /usr/local/bin/pacman   # setup's Arch steps

echo "=== setup never runs as root"
out=$(cd /src && bin/setup --dry-run status 2>&1)
if grep -q 'run setup as your user' <<<"$out"; then echo "ok: refused"; else echo "$out"; bad "setup ran as root"; fi

echo "=== a folder that holds other projects is never taken over"
install -d -m 0700 -o u -g u /opt/mine && su u -c 'mkdir /opt/mine/thesis && git clone -q /srv/git/archminimal-setup.git /opt/mine/archminimal-setup'
out=$(su u -c "cd /opt/mine/archminimal-setup && GIT_BASE=/srv/git PROJECTS=/opt/mine bin/setup --yes repos" 2>&1)
if grep -q 'also holds thesis' <<<"$out" && [ "$(stat -c %U /opt/mine)" = u ]; then echo "ok: refused, nothing changed"
else echo "$out"; bad "a folder with other projects was taken over"; fi

echo "=== a top folder is never taken over"
out=$(su u -c "cd /opt/mine/archminimal-setup && GIT_BASE=/srv/git PROJECTS=/opt bin/setup --yes repos" 2>&1)
if grep -q 'below a top folder' <<<"$out" && [ "$(stat -c %U /opt)" = root ] && [ "$(stat -c %a /opt)" = 755 ]; then echo "ok: refused"
else echo "$out"; bad "/opt was accepted"; fi

for p in /opt/ //opt /opt/.. /opt/archminimal/.; do
  out=$(su u -c "cd /opt/mine/archminimal-setup && GIT_BASE=/srv/git PROJECTS='$p' bin/setup --yes repos" 2>&1)
  grep -q 'plain absolute path' <<<"$out" || { echo "$out"; bad "PROJECTS=$p was accepted"; }
done
[ "$(stat -c '%U %a' /opt)" = "root 755" ] && echo "ok: /opt in disguise refused" || bad "/opt changed"

echo "=== a PROJECTS below a folder the user owns is refused"
out=$(su u -c "cd /opt/mine/archminimal-setup && GIT_BASE=/srv/git PROJECTS=/home/u/am bin/setup --yes repos" 2>&1)
if grep -q 'a folder above /home/u/am can be changed by a user' <<<"$out"; then echo "ok: refused"; else echo "$out"; bad "PROJECTS under home was accepted"; fi

# the old layout: /opt/archminimal is u's 0700, with u's clones of setup, hypr and zsh (local changes)
install -d -m 0700 -o u -g u /opt/archminimal
su u -c 'cd /opt/archminimal && git clone -q /srv/git/archminimal-setup.git && git clone -q /srv/git/archminimal-hypr.git &&
  git clone -q /srv/git/zsh.git && echo mine > zsh/local.txt && echo mine > archminimal-hypr/local.txt && mkdir -p plugins/nvim'
echo "=== repos from the user's setup: moves root's repos, then asks to go on from root's"
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes repos" 2>&1); echo "$out" | tail -3
grep -q 'go on from root' <<<"$out" || bad "no hand-over message"
grep -q 'restart your shell' <<<"$out" || bad "no restart hint after moving zsh"
[ -f /home/u/projects/archminimal-hypr/local.txt ] || bad "hypr's local change not kept in the working copy"
[ -d /home/u/projects/archminimal-setup/.git ] || bad "setup not moved"
for r in $ROOT_REPOS; do
  [ -n "$(find /opt/archminimal/$r -maxdepth 0 -user root)" ] && [ -z "$(find /opt/archminimal/$r ! -user root -print -quit)" ] || bad "$r not root-owned"
  [ -z "$(find /opt/archminimal/$r -perm /022 ! -type l -print -quit)" ] || bad "$r writable by group/others"
done
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes repos" 2>&1) || { echo "$out"; bad "repos from root's setup failed"; }
for r in zsh tmux nvim; do
  [ -d /home/u/.local/src/$r/.git ] && [ "$(stat -c %U /home/u/.local/src/$r)" = u ] || bad "$r is not u's, in ~/.local/src"
  [ ! -e /opt/archminimal/$r ] || bad "$r still in /opt/archminimal"
done
[ -f /home/u/.local/src/zsh/local.txt ] || bad "zsh's local change lost in the move"
[ "$(stat -c %a /home/u/.local/src)" = 700 ] || bad "~/.local/src is $(stat -c %a /home/u/.local/src)"
[ -e /tmp/linked-zsh ] || bad "zsh not relinked after the move"
[ "$(stat -c '%U:%G %a' /opt/archminimal)" = "root:u 750" ] || bad "folder is $(stat -c '%U:%G %a' /opt/archminimal)"
[ "$(stat -c %U /opt/archminimal/plugins)" = u ] || bad "plugins not u's"
su u -c 'git -C /opt/archminimal/archminimal-hypr status --short' >/dev/null 2>&1 || bad "user's git refuses root's checkout"
su u -c 'cat /opt/archminimal/archminimal-setup/README.md' >/dev/null || bad "user can't read root's checkout"

echo "=== a host-key path from the environment is never removed"
su u -c "touch /tmp/victim && cd /opt/archminimal/archminimal-setup && HOSTS_COPY=/tmp/victim $E bin/setup --yes repos" >/dev/null 2>&1
if [ -e /tmp/victim ]; then echo "ok: kept"; else bad "setup removed a file named by HOSTS_COPY"; fi

echo "=== the user's working copy of setup can't touch root's repos"
out=$(su u -c "cd /home/u/projects/archminimal-setup && $E bin/setup --yes repos" 2>&1)
if grep -q 'which a user can change' <<<"$out"; then echo "ok: refused"; else echo "$out"; bad "working copy of setup ran repos"; fi

echo "=== root's setup: update again, try a branch, status, back to main"
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes repos" 2>&1) || { echo "$out"; bad "second repos run failed"; }
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes try zsh main" 2>&1)
if grep -q 'zsh, tmux and nvim are yours' <<<"$out"; then echo "ok: try refuses the user's repos"; else echo "$out"; bad "try took a user repo"; fi
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes try archminimal-hypr feature/y" 2>&1)
if [ -e /tmp/tried-install ] && [ -e /tmp/tried-privacy ]; then echo "ok: the branch's steps ran"; else echo "$out"; bad "try did not install the branch"; fi
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes status" 2>&1); rc=$?
if [ $rc = 0 ] && grep -q 'not main' <<<"$out"; then echo "ok: status shows the try"; else echo "$out"; bad "status failed ($rc) or does not show the try"; fi
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes try archminimal-hypr feature/link" 2>&1)
if grep -q 'has a symlink' <<<"$out" && [ ! -e /opt/archminimal/archminimal-hypr/link ]; then echo "ok: try refuses a branch with a symlink"
else echo "$out"; bad "a symlink branch was checked out"; fi
echo mine > /opt/archminimal/archminimal-hypr/GNUmakefile
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes try archminimal-hypr feature/y" 2>&1)
if grep -q 'has local changes' <<<"$out"; then echo "ok: try refuses an untracked file"; else echo "$out"; bad "try ran with an untracked GNUmakefile"; fi
rm /opt/archminimal/archminimal-hypr/GNUmakefile
echo mine >> /opt/archminimal/archminimal-hypr/Makefile
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes try archminimal-hypr feature/y" 2>&1)
if grep -q 'has local changes' <<<"$out"; then echo "ok: try refuses a changed checkout"; else echo "$out"; bad "try ran on a changed checkout"; fi
git -C /opt/archminimal/archminimal-hypr checkout -q -- Makefile
su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes repos" >/dev/null 2>&1
if [ "$(git -C /opt/archminimal/archminimal-hypr branch --show-current)" = main ]; then echo "ok: back on main"; else bad "not back on main"; fi
git -C /srv/git/archminimal-hypr.git update-ref refs/heads/main refs/heads/feature/link
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes repos" 2>&1)
if grep -q 'main has a symlink' <<<"$out" && [ ! -e /opt/archminimal/archminimal-hypr/link ]; then echo "ok: update refuses a main with a symlink"
else echo "$out"; bad "a symlink on main reached root's checkout"; fi

echo "=== a root-owned checkout someone else can change is refused"
chmod g+w /opt/archminimal/archminimal-browser/.git/config
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes repos" 2>&1)
if grep -q 'someone else could change part of it' <<<"$out"; then echo "ok: refused"; else echo "$out"; bad "a group-writable .git/config passed"; fi

echo "=== a tool in both places is refused, nothing changed"
chmod g-w /opt/archminimal/archminimal-browser/.git/config
cp -a /home/u/.local/src/nvim /opt/archminimal/nvim
out=$(su u -c "cd /opt/archminimal/archminimal-setup && $E bin/setup --yes repos" 2>&1)
if grep -q 'nvim is in both' <<<"$out" && [ -d /opt/archminimal/nvim ] && [ -d /home/u/.local/src/nvim/.git ]; then echo "ok: refused"
else echo "$out"; bad "nvim in both places was not refused"; fi
rm -rf /opt/archminimal/nvim

[ -z "$(find /srv/git ! -user root -print -quit)" ] || bad "the mirror's objects changed owner (hard links)"
if [ $fail = 0 ]; then echo "setup test: ok"; else echo "setup test: FAIL"; exit 1; fi
