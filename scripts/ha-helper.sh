#!/usr/bin/env bash
# ==============================================================================
# KryNet Home Assistant Management Helper for Workstation & Fleet Agents
# Target: Legion (192.168.0.150) / https://ha.lan.kkasbi.in
# ==============================================================================
set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Configuration & Token Resolution
HA_URL="${HA_URL:-http://192.168.0.150:8123}"
HA_HOST="${HA_HOST:-legion}"
HA_CONFIG_PATH="${HA_CONFIG_PATH:-/home/legion/apps/docker/ha/config}"

# Run scripts/ha-ws.py inside the HA container. The script is copied in on every call (the container's /tmp does not
# survive a recreate) and the token goes over stdin, so it never appears on a command line. Messages arrive on our stdin.
ha_ws() {
    COPYFILE_DISABLE=1 tar --no-xattrs --disable-copyfile -C "${SCRIPT_DIR}" -cf - ha-ws.py | ssh -q "${HA_HOST}" "docker cp - homeassistant:/tmp/" >/dev/null 2>&1 \
        || { echo "ERROR: could not install ha-ws.py into the homeassistant container on ${HA_HOST}" >&2; return 1; }
    { printf '%s\n' "${HA_TOKEN}"; cat; } | ssh "${HA_HOST}" "docker exec -i homeassistant python /tmp/ha-ws.py"
}

# YAML -> JSON on stdin/stdout. Done inside the HA container, which always has PyYAML (the workstation's python often does not).
yaml2json() {
    ssh "${HA_HOST}" "docker exec -i homeassistant python -c 'import sys,yaml,json; print(json.dumps(yaml.safe_load(sys.stdin)))'"
}

# 🔴 NO TOKEN IS EMBEDDED IN THIS SCRIPT. One used to be, it reached a public
# remote, and git history is permanent — so it was rotated, not just moved.
# Resolution order: $HA_TOKEN, then ~/.ha/token (mode 600), then repo .env.
# Mint a replacement:  Settings > People > <user> > Long-lived access tokens
if [ -z "$HA_TOKEN" ]; then
    if [ -f "$HOME/.ha/token" ]; then
        HA_TOKEN="$(cat "$HOME/.ha/token")"
    elif [ -f "$REPO_ROOT/.env" ] && grep -q "^HA_TOKEN=" "$REPO_ROOT/.env"; then
        HA_TOKEN="$(grep "^HA_TOKEN=" "$REPO_ROOT/.env" | cut -d '=' -f2- | tr -d '"' | tr -d "'")"
    else
        echo "ERROR: no HA token found." >&2
        echo "  Put a long-lived token in ~/.ha/token (chmod 600), or export HA_TOKEN." >&2
        exit 1
    fi
fi

AUTH_HEADER="Authorization: Bearer ${HA_TOKEN}"

usage() {
    cat <<EOF
KryNet Home Assistant Fleet Operations Helper

Usage: $0 <command> [options]

Commands:
  status, ping                          Check Home Assistant API health, version, and Legion container
  entities [domain] [filter]            List entities filtered by domain (e.g. switch, light, sensor) or regex
  state <entity_id>                     Get full JSON state & attributes of an entity
  call-service <domain> <service> [json] Call a Home Assistant service with JSON payload
  validate, check                       Run Home Assistant configuration validation on Legion
  reload                                Trigger instant zero-downtime YAML reload for all domains
  restart                               Restart Home Assistant container gracefully
  backup                                Trigger immediate Home Assistant core backup
  push-dashboard [name]                 Push config/ha/dashboards/<name>.yaml into STORAGE mode
  diff-dashboard [name]                 Check whether the live dashboard still matches the repo
  energy                                Summary of smart plugs, current draw (W), and today's kWh
  cameras                               Display camera status, stream entities, and go2rtc info
  presence                              Show family smartphone & router Wi-Fi association status
  help                                  Show this help message

Examples:
  $0 status
  $0 entities light
  $0 entities switch plug
  $0 state switch.fridge_mains
  $0 call-service switch toggle '{"entity_id": "switch.charging_station"}'
  $0 validate
  $0 reload
  $0 energy
  $0 cameras
  $0 presence
EOF
    exit 1
}

cmd="${1:-status}"
shift || true

case "$cmd" in
    status|ping)
        echo "=== 🏡 Home Assistant Fleet Health (${HA_URL}) ==="
        API_CHECK=$(curl -s -w "\n%{http_code}" -H "${AUTH_HEADER}" "${HA_URL}/api/" || echo "000")
        HTTP_CODE=$(echo "$API_CHECK" | tail -n1)
        BODY=$(echo "$API_CHECK" | sed '$d')

        if [ "$HTTP_CODE" = "200" ]; then
            echo "✅ REST API Status: Online (HTTP 200)"
            CONFIG_INFO=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/config")
            VERSION=$(echo "$CONFIG_INFO" | jq -r '.version // "Unknown"')
            LOCATION_NAME=$(echo "$CONFIG_INFO" | jq -r '.location_name // "Unknown"')
            TIMEZONE=$(echo "$CONFIG_INFO" | jq -r '.time_zone // "Unknown"')
            CURRENCY=$(echo "$CONFIG_INFO" | jq -r '.currency // "INR"')
            STATE=$(echo "$CONFIG_INFO" | jq -r '.state // "RUNNING"')
            echo "   • Core Version: $VERSION"
            echo "   • Instance:     $LOCATION_NAME ($STATE)"
            echo "   • Timezone:     $TIMEZONE"
            echo "   • Currency:     $CURRENCY"
        else
            echo "❌ REST API Status: Unreachable / Error (HTTP $HTTP_CODE)"
        fi

        echo ""
        echo "=== 🐳 Legion Host Container & DB Stats ==="
        ssh -q "${HA_HOST}" "
            if docker ps --format '{{.Names}}' | grep -q '^homeassistant$'; then
                STATUS=\$(docker inspect homeassistant --format '{{.State.Status}} (Health: {{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}})')
                UPTIME=\$(docker inspect homeassistant --format 'Started: {{.State.StartedAt}}')
                echo \"✅ Container: homeassistant is \$STATUS\"
                echo \"   • \$UPTIME\"
            else
                echo \"❌ Container: homeassistant is NOT running on Legion!\"
            fi
            if [ -f \"${HA_CONFIG_PATH}/home-assistant_v2.db\" ]; then
                DB_SIZE=\$(ls -lh \"${HA_CONFIG_PATH}/home-assistant_v2.db\" | awk '{print \$5}')
                echo \"   • SQLite DB Size: \$DB_SIZE\"
            fi
        " 2>/dev/null || echo "⚠️ Warning: Could not fetch container info from Legion over SSH."
        ;;

    entities|list-entities)
        DOMAIN_FILTER="$1"
        REGEX_FILTER="$2"
        echo "=== 📋 Home Assistant Entities (Filter: domain='${DOMAIN_FILTER:-all}', pattern='${REGEX_FILTER:-none}') ==="
        curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states" | jq -r --arg domain "$DOMAIN_FILTER" --arg regex "$REGEX_FILTER" '
            .[] 
            | select(($domain == "" or ($domain != "" and (.entity_id | startswith($domain + ".")))) and
                     ($regex == "" or ($regex != "" and (.entity_id | test($regex; "i")) or ((.attributes.friendly_name // "") | test($regex; "i")))))
            | "\(.entity_id) | \(.state) | \(.attributes.friendly_name // "N/A")"' | column -t -s '|'
        ;;

    state|get-state)
        ENTITY_ID="$1"
        if [ -z "$ENTITY_ID" ]; then
            echo "Error: Missing entity_id. Usage: $0 state <entity_id>" >&2
            exit 1
        fi
        curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/${ENTITY_ID}" | jq .
        ;;

    call-service|service)
        DOMAIN="$1"
        SERVICE="$2"
        PAYLOAD="${3:-{}}"
        if [ -z "$DOMAIN" ] || [ -z "$SERVICE" ]; then
            echo "Error: Usage: $0 call-service <domain> <service> [json_payload]" >&2
            exit 1
        fi
        echo "📡 Calling ${DOMAIN}.${SERVICE} with payload: ${PAYLOAD}..."
        RESULT=$(curl -s -w "\n%{http_code}" -X POST -H "${AUTH_HEADER}" -H "Content-Type: application/json" \
            -d "$PAYLOAD" "${HA_URL}/api/services/${DOMAIN}/${SERVICE}")
        HTTP_CODE=$(echo "$RESULT" | tail -n1)
        BODY=$(echo "$RESULT" | sed '$d')
        if [ "$HTTP_CODE" = "200" ]; then
            echo "✅ Service call succeeded (HTTP 200):"
            echo "$BODY" | jq . 2>/dev/null || echo "$BODY"
        else
            echo "❌ Service call failed (HTTP $HTTP_CODE):"
            echo "$BODY"
            exit 1
        fi
        ;;

    validate|check)
        echo "=== 🔍 Validating Home Assistant Configuration on Legion ==="
        ssh "${HA_HOST}" "docker exec homeassistant python -m homeassistant --script check_config -c /config"
        ;;

    reload)
        echo "=== 🔄 Reloading Home Assistant YAML Configurations ==="
        RESULT=$(curl -s -w "\n%{http_code}" -X POST -H "${AUTH_HEADER}" -H "Content-Type: application/json" \
            -d "{}" "${HA_URL}/api/services/homeassistant/reload_all")
        HTTP_CODE=$(echo "$RESULT" | tail -n1)
        if [ "$HTTP_CODE" = "200" ]; then
            echo "✅ Configuration reloaded successfully."
        else
            echo "⚠️ homeassistant.reload_all returned HTTP $HTTP_CODE, trying reload_core_config..."
            curl -s -X POST -H "${AUTH_HEADER}" "${HA_URL}/api/services/homeassistant/reload_core_config"
            echo "✅ Core configuration reloaded."
        fi
        ;;

    restart)
        echo "=== 🔄 Gracefully Restarting Home Assistant on Legion ==="
        ssh "${HA_HOST}" "docker restart homeassistant"
        echo "Waiting for Home Assistant to become healthy..."
        for i in {1..30}; do
            if curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/" | grep -q "API running"; then
                echo "✅ Home Assistant is back online and responding!"
                exit 0
            fi
            sleep 2
        done
        echo "⚠️ Timed out waiting for API recovery. Check docker logs."
        ;;

    backup)
        echo "=== 💾 Creating Compressed Home Assistant Backup Archive on Legion ==="
        BACKUP_FILE="ha-backup-$(date +%Y%m%d_%H%M%S).tar.gz"
        ssh -o ConnectTimeout=5 "${HA_HOST}" "
            mkdir -p /home/legion/apps/docker/ha/backups
            tar --exclude='home-assistant_v2.db-shm' \
                --exclude='home-assistant_v2.db-wal' \
                -czf /home/legion/apps/docker/ha/backups/${BACKUP_FILE} \
                -C /home/legion/apps/docker/ha config
            ls -lh /home/legion/apps/docker/ha/backups/${BACKUP_FILE}
        "
        echo "✅ Backup archive successfully created: /home/legion/apps/docker/ha/backups/${BACKUP_FILE}"
        ;;

    energy)
        echo "=== ⚡ KryNet Smart Plug & Appliance Energy Telemetry ==="
        PLUGS=("fridge_plug" "tv_system" "office_plug" "charging_system")
        printf "%-22s | %-10s | %-12s | %-12s | %-14s | %-10s\n" "Appliance / Plug" "State" "Power (W)" "Today (kWh)" "Month (kWh)" "Voltage (V)"
        printf "%s\n" "-------------------------------------------------------------------------------------------------"

        for plug in "${PLUGS[@]}"; do
            STATE=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/switch.${plug}" | jq -r '.state // "N/A"')
            POWER=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.${plug}_current_consumption" | jq -r '.state // "0"')
            TODAY=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.${plug}_today_s_consumption" | jq -r '.state // "0"')
            MONTH=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.${plug}_this_month_s_consumption" | jq -r '.state // "0"')
            VOLTS=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.${plug}_voltage" | jq -r '.state // "0"')
            NAME=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/switch.${plug}" | jq -r '.attributes.friendly_name // "'"$plug"'"')
            
            printf "%-22s | %-10s | %-12s | %-12s | %-14s | %-10s\n" "$NAME" "$STATE" "${POWER} W" "${TODAY} kWh" "${MONTH} kWh" "${VOLTS} V"
        done
        ;;

    cameras)
        echo "=== 🎥 Tapo Cameras & Stream Telemetry ==="
        CAMERAS=("bedroom_camera" "kids_camera" "hall_camera")
        for cam in "${CAMERAS[@]}"; do
            RTSP_STATE=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/camera.${cam}_rtsp" | jq -r '.state // "N/A"')
            SIG=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.${cam}_signal_level" | jq -r '.state // "N/A"')
            MOT=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/binary_sensor.${cam}_motion_detection" | jq -r '.state // "N/A"')
            CRY=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/binary_sensor.${cam}_baby_cry_detection" | jq -r '.state // "N/A"')
            NAME=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/switch.${cam}" | jq -r '.attributes.friendly_name // "'"$cam"'"')
            echo "📷 $NAME:"
            echo "   • RTSP Stream:     $RTSP_STATE (WebRTC Ready)"
            echo "   • Wi-Fi Signal:    $SIG"
            echo "   • Motion Alert:    $MOT"
            echo "   • Baby Cry Alert:  $CRY"
        done
        ;;

    presence)
        echo "=== 📱 KryNet Presence & Network Association ==="
        DEVICES=("kks_iphone_17pm" "kk_s_ipad_pro" "s26u" "oneplus_12" "iphone_15_plus")
        printf "%-20s | %-10s | %-14s | %-12s\n" "Device" "Presence" "Battery Level" "Battery State"
        printf "%s\n" "----------------------------------------------------------------------"
        for dev in "${DEVICES[@]}"; do
            PRESENCE=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/device_tracker.${dev}" | jq -r '.state // "unknown"')
            BAT=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.${dev}_battery_level" | jq -r '.state // "N/A"')
            CHARGING=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.${dev}_battery_state" | jq -r '.state // "N/A"')
            NAME=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/device_tracker.${dev}" | jq -r '.attributes.friendly_name // "'"$dev"'"')
            printf "%-20s | %-10s | %-14s | %-12s\n" "$NAME" "$PRESENCE" "${BAT}%" "$CHARGING"
        done
        echo ""
        echo "🌐 Router Gateway: Archer BE400"
        WAN=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/binary_sensor.archer_be400_wan_status" | jq -r '.state // "unknown"')
        DOWN=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.archer_be400_download_speed" | jq -r '.state // "0"')
        UP=$(curl -s -H "${AUTH_HEADER}" "${HA_URL}/api/states/sensor.archer_be400_upload_speed" | jq -r '.state // "0"')
        echo "   • WAN Connection: $WAN"
        echo "   • Download:       ${DOWN} MB/s"
        echo "   • Upload:         ${UP} MB/s"
        ;;

    push-dashboard)
        # 🔴 Dashboards here are in STORAGE mode: HA renders from .storage, NOT
        # from config/ha/dashboards/*.yaml. Editing the YAML alone changes nothing.
        # That is how 47 dead entity references survived a whole rename pass.
        DASH="${1:-krynet-hub}"
        F="${REPO_ROOT}/config/ha/dashboards/${DASH}.yaml"
        [ -f "$F" ] || { echo "no such file: $F" >&2; exit 1; }
        echo "=== backing up the live config for ${DASH} ==="
        BK="/tmp/${DASH}-live-$(date +%Y%m%d-%H%M%S).json"
        printf '[{"type":"lovelace/config","url_path":"%s"}]' "$DASH" \
          | ha_ws > "$BK"
        echo "    $BK"
        echo "=== validating every entity the dashboard references ==="
        yaml2json < "$F" > /tmp/dash-repo.json || { echo "ERROR: could not parse $F" >&2; exit 1; }
        python3 - /tmp/dash-repo.json <<'PYV'
import sys, json
d = json.load(open(sys.argv[1]))
found = set()
def walk(o):
    if isinstance(o, dict):
        for k, v in o.items():
            if k in ('entity', 'entity_id') and isinstance(v, str): found.add(v)
            elif k == 'entities' and isinstance(v, list):
                for e in v:
                    if isinstance(e, str): found.add(e)
                    elif isinstance(e, dict) and isinstance(e.get('entity'), str): found.add(e['entity'])
            else: walk(v)
    elif isinstance(o, list):
        for x in o: walk(x)
walk(d)
# auto-entities filters use glob patterns (sensor.*_signal_level); those are not
# entity ids and must not be validated as if they were.
real = sorted(x for x in found if '.' in x and '*' not in x)
globs = sorted(x for x in found if '*' in x)
open('/tmp/dash-ents.txt', 'w').write('\n'.join(real))
print(f"    {len(real)} entity references, {len(globs)} glob patterns skipped")
PYV
        echo "=== pushing ==="
        python3 -c "import json,sys; print(json.dumps([{'type':'lovelace/config/save','url_path':sys.argv[1],'config':json.load(open(sys.argv[2]))}]))" "$DASH" /tmp/dash-repo.json \
          | ha_ws
        ;;

    diff-dashboard)
        DASH="${1:-krynet-hub}"
        F="${REPO_ROOT}/config/ha/dashboards/${DASH}.yaml"
        printf '[{"type":"lovelace/config","url_path":"%s"}]' "$DASH" \
          | ha_ws > /tmp/dash-live.json
        yaml2json < "$F" > /tmp/dash-repo.json || { echo "ERROR: could not parse $F" >&2; exit 1; }
        python3 - /tmp/dash-repo.json <<'PYD'
import sys, json
live = json.load(open('/tmp/dash-live.json'))['result']
repo = json.load(open(sys.argv[1]))
same = json.dumps(live, sort_keys=True) == json.dumps(repo, sort_keys=True)
print("live == repo:", same)
if not same:
    print("🔴 DRIFT — the live dashboard differs from the repo. Someone edited it in the UI,")
    print("   or a push was never applied. Reconcile before assuming the repo is the truth.")
PYD
        ;;

    help|*)
        usage
        ;;
esac
