#!/bin/bash
# ADR-0016 in an Arch container (make test-container): `setup ai-memory` refuses a download that
# doesn't match the pinned sum, installs the release for the user, wires stand-ins for Claude Code,
# Codex and agy, points Codex at the bridge (tool approvals kept, a second run changes nothing), and
# the bridge answers with no token in the environment. No systemd user session in a container:
# AI_MEMORY_SERVICE=0, and the server is started by hand.
set -u
fail=0; bad() { echo "TEST FAIL: $*"; fail=1; }
pacman -Syu --disable-sandbox --noconfirm --needed sudo python diffutils >/dev/null 2>&1 || { echo "TEST FAIL: pacman"; exit 1; }
useradd -m -s /bin/bash u && echo 'u ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/u
cp -r /src /tmp/setup
D=/home/u/.local/share/ai-memory B=/home/u/.local/bin/ai-memory
run() { su u -c "PATH=/home/u/.local/bin:\$PATH AI_MEMORY_SERVICE=0 $1 --yes ai-memory" 2>&1; }

echo "=== a download that doesn't match the pinned sum: refused, nothing installed"
sed 's/^AI_MEMORY_SHA256_\(aarch64\|x86_64\)=.*/AI_MEMORY_SHA256_\1=0000000000000000000000000000000000000000000000000000000000000000/' \
  /tmp/setup/bin/setup > /tmp/setup-badsum && chmod 755 /tmp/setup-badsum
out=$(run /tmp/setup-badsum)
grep -q "doesn't match the pinned SHA-256" <<<"$out" || { echo "$out"; bad "wrong sum not refused"; }
[ ! -e $B ] || bad "binary installed despite a wrong sum"

echo "=== no agent installed: the release only"
out=$(run /tmp/setup/bin/setup) || { echo "$out"; bad "install failed"; }
su u -c "$B --version" | grep -qx 'ai-memory [0-9.]*' || bad "binary doesn't run"
[ -d $D/hooks/claude-code ] && [ -d $D/hooks/codex ] && [ -d $D/hooks/antigravity-cli ] || bad "hook bundle missing"
grep -q 'no agent installed' <<<"$out" || bad "no 'no agent' note"

echo "=== stand-in agents, the server started by hand"
mkdir -p /home/u/.codex /home/u/.gemini/config /home/u/.claude
# shellcheck disable=SC2016  # the stand-in's own $*
printf '#!/bin/sh\necho "$*" >> /tmp/claude-calls\ncase "$1" in --version) echo "2.0.0 (Claude Code)";; esac\nexit 0\n' > /home/u/.local/bin/claude
printf '#!/bin/sh\nexit 0\n' > /home/u/.local/bin/codex
printf '#!/bin/sh\nexit 0\n' > /home/u/.local/bin/agy
chmod 755 /home/u/.local/bin/claude /home/u/.local/bin/codex /home/u/.local/bin/agy
chown -R u:u /home/u
su u -c "$B --data-dir $D init" >/dev/null 2>&1 || bad "init failed"
su u -c "nohup $B --data-dir $D serve --transport http >/tmp/serve.log 2>&1 &"
for _ in $(seq 60); do su u -c "$B --data-dir $D healthcheck" >/dev/null 2>&1 && break; sleep 1; done
su u -c "$B --data-dir $D healthcheck" >/dev/null 2>&1 || { tail -5 /tmp/serve.log; bad "server didn't start"; }

echo "=== wire the three"
out=$(run /tmp/setup/bin/setup) || { echo "$out" | tail -20; bad "setup ai-memory failed"; }
c=/home/u/.codex/config.toml
entry=$(sed -n '/^\[mcp_servers\.ai-memory\]$/,/^\[/p' $c)
grep -q '^command = "/home/u/.local/bin/ai-memory"$' <<<"$entry" || { echo "$entry"; bad "Codex not on the bridge"; }
grep -q '"--data-dir", "/home/u/.local/share/ai-memory"' <<<"$entry" || bad "bridge has no data dir"
grep -qE '^(url|bearer_token_env_var) *=' <<<"$entry" && bad "Codex still has the HTTP entry"
tables=$(grep -c '^\[mcp_servers\.ai-memory\.tools\.' $c)
[ "$tables" -gt 0 ] || bad "Codex's tool approvals gone"
grep -q 'ai-memory' /home/u/.gemini/config/mcp_config.json || bad "agy has no MCP entry"
grep -q 'ai-memory' /home/u/.gemini/config/hooks.json 2>/dev/null || bad "agy has no hooks"
grep -q 'mcp' /tmp/claude-calls 2>/dev/null || grep -qs 'ai-memory' /home/u/.claude.json /home/u/.claude/settings.json || bad "Claude Code not wired"
grep -q 'restart Claude Code' <<<"$out" || bad "no restart hint"

echo "=== again: Codex's config unchanged"
cp $c /tmp/codex-before
out=$(run /tmp/setup/bin/setup) || { echo "$out" | tail -20; bad "second run failed"; }
cmp -s $c /tmp/codex-before || { diff /tmp/codex-before $c | head; bad "second run changed Codex's config"; }

echo "=== the bridge answers with no token in the environment"
cat > /tmp/probe.py <<'P'
import json, subprocess, sys
msgs = [{"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "t", "version": "0"}}},
        {"jsonrpc": "2.0", "method": "notifications/initialized"},
        {"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": "memory_status", "arguments": {}}}]
p = subprocess.run(sys.argv[1:], input="\n".join(map(json.dumps, msgs)) + "\n", capture_output=True, text=True, timeout=60)
for line in p.stdout.splitlines():
    try: m = json.loads(line)
    except ValueError: continue
    if m.get("id") == 2:
        sys.exit(0 if "error" not in m and not m.get("result", {}).get("isError") else 1)
sys.exit(1)
P
args=$(python -c 'import re,sys; print(" ".join(re.findall(r"\"([^\"]*)\"", sys.argv[1])))' "$(grep '^args = ' <<<"$entry")")
su u -c "cd /tmp && env -i HOME=/home/u PATH=/usr/bin:/bin python /tmp/probe.py $B $args" || bad "memory_status through the bridge failed"

if [ $fail = 0 ]; then echo "ai-memory test: ok"; else echo "ai-memory test: FAIL"; exit 1; fi
