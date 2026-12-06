#!/usr/bin/env bash
# Report where the LIVE fleet differs from this repository.
#
# WHY THIS EXISTS
# 🔴 Nothing in this repo is applied automatically — no GitOps loop, no webhook, no
# auto-pull. Portainer keeps its OWN copy of every stack's compose content, and the live
# Caddyfile is a bind mount separate from the checkout. So the repo drifts silently, in
# both directions, and the only thing that ever notices is a human remembering to look.
#
# It compares, per node:
#   * each Portainer stack's stored compose content  vs  stacks/<node>/<stack>.yml
#   * the live Caddyfile                             vs  config/caddy/Caddyfile
#   * the live Home Assistant configs                vs  config/ha/*.yaml
#
# 🔴 Stack name must equal the repo FILENAME. That is why the four Prime files were
# renamed on 2026-09-13 — without it this reports four false positives every night and
# then gets ignored, which is worse than not running it.
#
# ⚠️ Trailing-whitespace differences are normalised away. Portainer round-trips content
# and reintroduces them, which produced phantom diffs when this was done by hand.
#
# Usage:  scripts/drift-check.sh [--quiet]     exit 0 = in sync, 1 = drift, 2 = could not check
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QUIET=0; [ "${1:-}" = "--quiet" ] && QUIET=1
DRIFT=0; UNCHECKED=0
say() { [ "$QUIET" = 1 ] || echo "$@"; }
problem() { echo "$@"; }

# Tokens live on the personal Mac by design; never write them to disk here.
# On the personal Mac the tokens are local; elsewhere read them from the Mac (-n: never eat stdin).
read_token() {
    if [ -r "$HOME/.portainer/$1" ]; then tr -d '[:space:]' < "$HOME/.portainer/$1"
    else ssh -n -o ConnectTimeout=8 personal-mac "cat ~/.portainer/$1" 2>/dev/null | tr -d '[:space:]'; fi
}
PRIME_TOKEN="$(read_token prime_token)"
if [ -z "$PRIME_TOKEN" ]; then
    problem "UNCHECKED: no Portainer token (is the personal Mac awake?)"
    exit 2
fi
PORTAINER_URL="${PORTAINER_PRIME_URL:-https://192.168.0.100:9443}"

# 🔴 Compare FUNCTION, not prose, and normalise three things that otherwise produce
# phantom drift every night — and noise is exactly how a drift checker earns being ignored.
#
#  1. Full-line and trailing COMMENTS. Documenting a stack in the repo is not drift.
#  2. Trailing whitespace. Portainer reintroduces it when it round-trips content.
#  3. The MISSING TRAILING NEWLINE — Portainer stores content without one while repo
#     files have one, and `diff` calls that a difference. That alone was 7 of the 16
#     "drifts" on the first run.
#
# 🔴 ORDER MATTERS. Full-line comments must be deleted FIRST: strip trailing comments
# first and "      # note" becomes a whitespace-only line that the full-line rule no
# longer matches, which then survives as phantom drift. And the blank-line rule must
# match WHITESPACE-only lines, not just empty ones.
#
# ⚠️ Still safe for a line that was COMMENTED OUT, which IS a functional change: the
# comment line is removed entirely rather than un-commented, so one side keeps the
# directive and the other does not, and the diff still fires.
# ⚠️ Would mangle a `#` inside a quoted value. None of these stacks has one.
norm() {
    sed -e '/^[[:space:]]*#/d' \
        -e 's/[[:space:]]#[^"'"'"']*$//' \
        -e 's/[[:space:]]*$//' \
        -e '/^[[:space:]]*$/d' "$1" | awk '{print}'
}

# 🔴 Every diff line passes through this before it is printed. On 2026-09-27 an unmasked diff
# printed a live `${FRIGATE_RTSP_PASSWORD:-<password>}` fallback into a transcript.
mask() {
    sed -E -e 's/(:-)[^}]*\}/\1***}/g' \
           -e 's#(://)[^/@[:space:]]+@#\1***@#g' \
           -e 's/(([A-Za-z0-9_-]*(PASS|SECRET|TOKEN|KEY|WEBHOOK|AUTH|CREDENTIAL)[A-Za-z0-9_-]*)[[:space:]]*[=:][[:space:]]*)[^$[:space:]][^[:space:]]*/\1***/Ig'
}

check_stacks() { # $1=api $2=token $3=node-dir-in-repo $4=endpointId
    local api="$1" token="$2" node="$3" eid="$4"
    local list
    list="$(curl -sk --max-time 30 -H "X-API-Key: $token" "$api/api/stacks")" || { problem "UNCHECKED: $node stack list failed"; UNCHECKED=1; return; }
    echo "$list" | python3 -c "
import json,sys
for s in json.load(sys.stdin):
    if s['EndpointId']==$eid:
        print('%s\t%s\t%s' % (s['Id'], s['Name'], s['Status']))" | while IFS=$'\t' read -r id name status; do
        local f="$REPO_ROOT/stacks/$node/$name.yml"
        if [ ! -f "$f" ]; then
            problem "DRIFT  $node/$name: live stack has NO file at stacks/$node/$name.yml"
            continue
        fi
        local live="/tmp/drift-live-$$-$id.yml"
        curl -sk --max-time 30 -H "X-API-Key: $token" "$api/api/stacks/$id/file" \
          | python3 -c 'import json,sys; sys.stdout.write(json.load(sys.stdin)["StackFileContent"])' > "$live" 2>/dev/null
        if [ ! -s "$live" ]; then
            problem "UNCHECKED $node/$name: could not read stored content"
            rm -f "$live"; continue
        fi
        if ! diff -q <(norm "$live") <(norm "$f") >/dev/null; then
            problem "DRIFT  $node/$name (stack id $id)"
            [ "$QUIET" = 1 ] || diff <(norm "$live") <(norm "$f") | head -12 | mask | sed 's/^/         /'
        else
            say "  ok    $node/$name"
        fi
        rm -f "$live"
    done
}

# 🔴 The `while` above runs in a subshell, so DRIFT set inside it would be lost.
# Count problems from the output instead — a subtle bug that would report "in sync" forever.
OUT="$(
  say "=== Portainer stacks ==="
  LEGION_EID=$(curl -sk --max-time 15 -H "X-API-Key: $PRIME_TOKEN" "$PORTAINER_URL/api/endpoints" | python3 -c 'import json,sys; eps=[e["Id"] for e in json.load(sys.stdin) if "legion" in e["Name"].lower()]; print(eps[0] if eps else 12)' 2>/dev/null || echo 12)
  check_stacks "$PORTAINER_URL" "$PRIME_TOKEN" prime  2
  check_stacks "$PORTAINER_URL" "$PRIME_TOKEN" legion "$LEGION_EID"

  say "=== Caddyfile (bind mount on Prime, not the checkout) ==="
  if ssh -o ConnectTimeout=8 prime "cat /mnt/andromeda/apps/caddy/Caddyfile" > /tmp/drift-caddy-$$ 2>/dev/null && [ -s /tmp/drift-caddy-$$ ]; then
      if diff -q <(norm /tmp/drift-caddy-$$) <(norm "$REPO_ROOT/config/caddy/Caddyfile") >/dev/null; then
          say "  ok    config/caddy/Caddyfile"
      else
          problem "DRIFT  config/caddy/Caddyfile"
      fi
  else
      problem "UNCHECKED config/caddy/Caddyfile: could not read live file"
  fi
  rm -f /tmp/drift-caddy-$$

  say "=== KryDash config (bind mount on Prime) ==="
  if ssh -o ConnectTimeout=8 prime "cat /mnt/andromeda/apps/krydash/dashboard.yaml" > /tmp/drift-krydash-$$ 2>/dev/null && [ -s /tmp/drift-krydash-$$ ]; then
      if diff -q <(norm /tmp/drift-krydash-$$) <(norm "$REPO_ROOT/config/krydash/dashboard.yaml") >/dev/null; then
          say "  ok    config/krydash/dashboard.yaml"
      else
          # It is a UI edit only when the LAST write was the editor. The editor writes dashboard.yaml.<ts>.bak
          # and renames the new file in at the same moment; prime-put-file never makes a .bak. The .bak files
          # outlive a sync, so their mere presence proves nothing: compare mtimes (one read-only ssh call).
          kd_times=$(ssh -o ConnectTimeout=8 prime 'cd /mnt/andromeda/apps/krydash && y=$(stat -c %Y dashboard.yaml); b=$(ls -1 dashboard.yaml.*.bak 2>/dev/null | sort | tail -1); [ -n "$b" ] && b=$(stat -c %Y "$b"); echo "$y ${b:-0}"' 2>/dev/null || echo "0 0")
          read -r kd_yaml kd_bak <<<"$kd_times"
          if [ "${kd_bak:-0}" -gt 0 ] && [ "${kd_bak:-0}" -ge $(( ${kd_yaml:-0} - 5 )) ]; then
              problem "DRIFT  config/krydash/dashboard.yaml: KryDash config edited in the UI; sync it into git (docs/KRYDASH.md 'Sync a UI edit into git'). Do NOT push the repo copy over it."
          else
              problem "DRIFT  config/krydash/dashboard.yaml"
          fi
      fi
  else
      problem "UNCHECKED config/krydash/dashboard.yaml: could not read live file"
  fi
  rm -f /tmp/drift-krydash-$$

  say "=== go2rtc config (bind mount on Legion) ==="
  if ssh -o ConnectTimeout=8 legion "cat /home/legion/apps/docker/go2rtc/go2rtc.yaml" > /tmp/drift-go2rtc-$$ 2>/dev/null && [ -s /tmp/drift-go2rtc-$$ ]; then
      if diff -q <(norm /tmp/drift-go2rtc-$$) <(norm "$REPO_ROOT/config/go2rtc/go2rtc.yaml") >/dev/null; then
          say "  ok    config/go2rtc/go2rtc.yaml"
      else
          problem "DRIFT  config/go2rtc/go2rtc.yaml"
          [ "$QUIET" = 1 ] || diff <(norm /tmp/drift-go2rtc-$$) <(norm "$REPO_ROOT/config/go2rtc/go2rtc.yaml") | head -12 | mask | sed 's/^/         /'
      fi
  else
      problem "UNCHECKED config/go2rtc/go2rtc.yaml: could not read live file"
  fi
  rm -f /tmp/drift-go2rtc-$$

  say "=== Home Assistant configs (bind mount on Legion) ==="
  for f in configuration.yaml automations.yaml scripts.yaml scenes.yaml; do
      if ssh -o ConnectTimeout=8 legion "cat /home/legion/apps/docker/ha/config/$f" > /tmp/drift-ha-$$ 2>/dev/null && [ -s /tmp/drift-ha-$$ ]; then
          if diff -q <(norm /tmp/drift-ha-$$) <(norm "$REPO_ROOT/config/ha/$f") >/dev/null; then
              say "  ok    config/ha/$f"
          else
              problem "DRIFT  config/ha/$f"
          fi
      else
          problem "UNCHECKED config/ha/$f"
      fi
      rm -f /tmp/drift-ha-$$
  done
)"
echo "$OUT"

# ⚠️ Dashboards are NOT compared here. They live in .storage (storage mode) as JSON that
# HA rewrites, so a text diff against the YAML is meaningless. Use
# `scripts/ha-helper.sh diff-dashboard <name>`, which compares semantically.

DRIFT_N=$(printf '%s\n' "$OUT" | grep -c '^DRIFT' || true)
UNCHK_N=$(printf '%s\n' "$OUT" | grep -c '^UNCHECKED' || true)
echo "---"
echo "drift: $DRIFT_N | unchecked: $UNCHK_N"
# 🔴 An unchecked item is NOT a pass. Reporting "in sync" when half the fleet was
# unreachable is the failure this whole script exists to avoid.
[ "$DRIFT_N" -gt 0 ] && exit 1
[ "$UNCHK_N" -gt 0 ] && exit 2
exit 0
