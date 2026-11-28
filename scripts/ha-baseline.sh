#!/usr/bin/env bash
# Usage: scripts/ha-baseline.sh <ha-host:port> <out-dir>      e.g. 192.168.0.150:8123 /tmp/ha-before
# WHY: a Home Assistant host move is judged against a measured baseline, not memory. Captures entity
# counts, the unavailable entity_id list (diff it after the move), automation on/off states, the
# `protected` label members and their states, and the emulated_hue light count. Read-only; the token
# is read from ~/.ha/token and never printed.
set -euo pipefail
HOSTPORT="${1:?host:port}"; OUT="${2:?out dir}"; HOST="${HOSTPORT%%:*}"
TOKEN="$(tr -d '[:space:]' < ~/.ha/token)"
mkdir -p "$OUT"; chmod 700 "$OUT"
api() { curl -s --max-time 20 -H "Authorization: Bearer $TOKEN" "http://$HOSTPORT$1"; }
api /api/states > "$OUT/states.json"
jq -r '.[]|select(.state=="unavailable")|.entity_id' "$OUT/states.json" | sort > "$OUT/unavailable.txt"
jq -r '.[]|select(.entity_id|startswith("automation."))|"\(.entity_id)=\(.state)"' "$OUT/states.json" | sort > "$OUT/automations.txt"
curl -s --max-time 20 -X POST -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"template":"{% for e in label_entities(\"protected\") %}{{ e }}={{ states(e) }}\n{% endfor %}"}' \
  "http://$HOSTPORT/api/template" | sort > "$OUT/protected.txt"
api /api/config | jq -r '"version=\(.version) state=\(.state)"' > "$OUT/config.txt"
HUE="$(curl -s --max-time 10 "http://$HOST:8080/api/pi/lights" | jq 'length' 2>/dev/null || echo n/a)"
UNAV="$(wc -l < "$OUT/unavailable.txt" | tr -d ' ')"
AUTO_TOTAL="$(wc -l < "$OUT/automations.txt" | tr -d ' ')"; AUTO_ON="$(grep -c '=on$' "$OUT/automations.txt" || true)"
PROT_TOTAL="$(wc -l < "$OUT/protected.txt" | tr -d ' ')"; PROT_ON="$(grep -c '=on$' "$OUT/protected.txt" || true)"
echo "entities=$(jq length "$OUT/states.json") unavailable=$UNAV automations_on=$AUTO_ON/$AUTO_TOTAL protected_on=$PROT_ON/$PROT_TOTAL hue=$HUE $(cat "$OUT/config.txt")" | tee "$OUT/summary.txt"
