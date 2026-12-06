#!/usr/bin/env bash
# Validate the whole fleet after a power loss, a multi-node restart, or any time the
# question is "is everything actually back?". READ-ONLY apart from touching automounts.
#
# WHY THIS EXISTS
# 🔴 A power cycle's damage is almost never "a container crashed". It is a container that
# FAILED TO START (exit 128, RestartCount=0), and Docker never retries a start failure the
# way it retries an exit. After the 2026-09-26 outage that was seven containers across two
# nodes, all showing a plain "Exited" with nothing restarting them:
#   * Legion booted a kernel with no NVIDIA module  -> every GPU container dead
#   * (historical, Agni era) Agni came up before Prime -> an SMB automount failed -> copyparty
# Neither shows up in Gatus as anything but "down", and neither says why.
#
# Works from the work laptop AND the personal Mac: it needs only `ssh prime|legion`,
# never a Portainer token. Prime's containers are read through Prime's own Dozzle, which already
# aggregates every node's agent — so a sleeping Mac does not blind it.
#
# HA checks need a long-lived token in $HA_TOKEN or ~/.ha/token; without one they report
# SKIP rather than passing silently.
#
# Usage:  scripts/fleet-validate.sh      exit 0 = healthy, 1 = findings, 2 = something unchecked
set -uo pipefail

FIND=0; UNCHECKED=0
SSH=(ssh -o ConnectTimeout=8 -o BatchMode=yes)
HA_URL="${HA_URL:-http://192.168.0.150:8123}"
section() { printf '\n== %s\n' "$*"; }
ok()   { echo "  ok    $*"; }
bad()  { echo "  FAIL  $*"; FIND=1; }
warn() { echo "  warn  $*"; }
skip() { echo "  SKIP  $*"; UNCHECKED=1; }
on()   { "${SSH[@]}" "$@"; }

section "Nodes — reachable, clock, failed units"
UP=" "
for n in prime legion; do
    out=$(on "$n" 'echo "boot=$(uptime -s) ntp=$(timedatectl show -p NTPSynchronized --value 2>/dev/null)"; systemctl --failed --no-legend --plain 2>/dev/null | awk "{print \$1}"' 2>/dev/null) \
        || { bad "$n unreachable over SSH (off the home LAN? node down?)"; continue; }
    UP="$UP$n "
    head=$(echo "$out" | head -1); failed=$(echo "$out" | tail -n +2 | tr '\n' ' ')
    case "$head" in *ntp=yes*) ok "$n $head" ;; *) bad "$n clock not NTP-synchronised: $head" ;; esac
    [ -n "${failed// /}" ] && bad "$n failed systemd units: $failed"
done
reach() { [[ "$UP" == *" $1 "* ]]; }

section "Containers — Legion (docker inspect)"
LEGION_IDS=""
if reach legion; then
    LEGION_IDS=$(on legion 'docker ps -aq' | tr '\n' ' ')
    on legion 'docker ps -aq | xargs -r docker inspect -f "{{.Name}}|{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{end}}|{{.HostConfig.RestartPolicy.Name}}|{{.State.ExitCode}}|{{.RestartCount}}|{{json .State.Error}}"' \
    | python3 -c '
import sys, json
node = sys.argv[1]; bad = 0; n = 0
for line in sys.stdin:
    name, st, health, policy, code, restarts, err = line.rstrip("\n").split("|", 6)
    n += 1; name = name.lstrip("/"); err = json.loads(err or "\"\"")
    # Intentionally paused containers (subgen when idle) are not failures when stopped cleanly (exit=0/137)
    if st != "running" and policy in ("always", "unless-stopped") and name not in ("subgen",):
        bad += 1
        kind = "START FAILURE (never retried)" if code == "128" and restarts == "0" else "exited"
        print("  FAIL  %s %s: %s exit=%s — %s" % (node, name, kind, code, err.splitlines()[-1][:160] if err else "no error recorded"))
    elif health == "unhealthy":
        bad += 1; print("  FAIL  %s %s: unhealthy" % (node, name))
print("  ok    %s %d containers, %d problems" % (node, n, bad) if not bad else "  ----  %s %d containers, %d problems" % (node, n, bad))
sys.exit(1 if bad else 0)' legion || FIND=1
else
    skip "legion containers"
fi

section "Containers — Prime (via Prime's Dozzle; no Portainer token needed)"
if reach prime && [ -n "$LEGION_IDS" ]; then
    on prime 'timeout 6 curl -sN http://localhost:8088/api/events/stream 2>/dev/null' \
    | python3 -c '
import sys, json
known = set(sys.argv[1].split())
ev = None
for line in sys.stdin:
    line = line.strip()
    if line.startswith("event:"): ev = line[6:].strip()
    elif line.startswith("data:") and ev == "containers-changed":
        hosts = {}
        for c in json.loads(line[5:]): hosts.setdefault(c["host"], []).append(c)
        prime = [cs for cs in hosts.values() if not any(c["id"][:12] in known for c in cs)]
        if len(prime) != 1:
            print("  SKIP  Prime not identifiable in Dozzle (%d candidate hosts)" % len(prime)); sys.exit(2)
        cs = prime[0]; bad = [c for c in cs if c["state"] != "running" or c.get("health") == "unhealthy"]
        for c in bad: print("  FAIL  prime %s: %s %s" % (c["name"], c["state"], c.get("health", "")))
        print("  %s prime %d containers, %d not running/healthy, %d report healthy" %
              ("ok   " if not bad else "---- ", len(cs), len(bad), sum(c.get("health") == "healthy" for c in cs)))
        sys.exit(1 if bad else 0)
print("  SKIP  Dozzle stream returned no container list"); sys.exit(2)' "$LEGION_IDS"
    rc=$?; [ $rc = 1 ] && FIND=1; [ $rc = 2 ] && UNCHECKED=1
else
    skip "Prime containers (needs Prime + Legion)"
fi

section "Legion GPU — driver loaded, and will it survive the NEXT reboot?"
if reach legion; then
    # 🔴 The driver is the no-dkms flavour: a precompiled module per kernel. unattended-upgrades
    # can install a new kernel without it, and nothing breaks until the next boot.
    on legion '
        if nvidia-smi --query-gpu=name,temperature.gpu --format=csv,noheader >/tmp/.nv 2>&1; then echo "ok    nvidia-smi: $(cat /tmp/.nv)"; else echo "FAIL  nvidia-smi: $(head -1 /tmp/.nv)"; fi; rm -f /tmp/.nv
        has() { dpkg -l "linux-modules-nvidia-*-$1" 2>/dev/null | grep -q "^ii"; }
        run=$(uname -r); new=$(ls /boot/vmlinuz-* | sed "s|/boot/vmlinuz-||" | sort -V | tail -1)
        has "$run" && echo "ok    NVIDIA module installed for running kernel $run" || echo "FAIL  no NVIDIA module for RUNNING kernel $run — fix: sudo apt-get install linux-modules-nvidia-595-server-open-generic, then reboot"
        [ "$new" != "$run" ] && { has "$new" && echo "ok    next-boot kernel $new has its NVIDIA module" || echo "FAIL  next reboot boots $new with NO NVIDIA module — every GPU container will fail to start"; }
        # 🔴 A running container can LOSE the GPU while the host keeps it: any systemctl daemon-reload
        # (every unattended-upgrade) strips the devices of a DeviceRequests-only GPU container
        # (seen 2026-09-30, 10-16, 11-28). The fix that holds is explicit /dev/nvidia* devices; the
        # /dev/char-link udev rule was disproved, so the links are deliberately not checked.
        for c in $(docker ps -q); do
            info=$(docker inspect -f "{{.Name}}|{{.HostConfig.Runtime}}|{{json .HostConfig.DeviceRequests}}" "$c")
            case "$info" in *"|nvidia|"*|*gpu*) ;; *) continue ;; esac
            n=${info%%|*}; n=${n#/}
            docker inspect -f "{{range .HostConfig.Devices}}{{.PathOnHost}} {{end}}" "$c" | grep -q "/dev/nvidia0" \
                || echo "FAIL  $n has a GPU reservation but no explicit /dev/nvidia0 device — the next daemon-reload strips the GPU (fleet-health post-outage.md §7)"
            out=$(docker exec "$c" nvidia-smi -L 2>&1 | head -1)
            case "$out" in "GPU "*) echo "ok    $n sees the GPU" ;;
                *"executable file not found"*|*"not found"*) echo "warn  $n has no nvidia-smi — GPU access unverifiable" ;;
                *) echo "FAIL  $n has LOST the GPU: $out — docker restart $n" ;; esac
        done
        true' | sed 's/^/  /' | tee /tmp/.fv_gpu
    grep -q FAIL /tmp/.fv_gpu && FIND=1; rm -f /tmp/.fv_gpu
else skip "Legion GPU"; fi

section "Remote mounts — touching each (an automount that failed at boot retries on access)"
for n in legion; do
    reach "$n" || { skip "$n mounts"; continue; }
    on "$n" 'for t in $(awk "!/^[[:space:]]*#/ && (\$3 ~ /^(cifs|nfs|nfs4)$/) {print \$2}" /etc/fstab); do
        timeout 20 ls "$t" >/dev/null 2>&1; findmnt -n "$t" >/dev/null && echo "ok    '"$n"' $t" || echo "FAIL  '"$n"' $t not mounted"; done' | sed 's/^/  /' | tee /tmp/.fv_mnt
    grep -q FAIL /tmp/.fv_mnt && FIND=1; rm -f /tmp/.fv_mnt
done

section "ZFS on Prime"
if reach prime; then
    on prime 'export PATH=$PATH:/usr/sbin
        s=$(zpool status -x); [ "$s" = "all pools are healthy" ] && echo "ok    $s" || echo "FAIL  $s"
        zpool list -H -o name,cap | while read p c; do [ "${c%\%}" -ge 80 ] && echo "FAIL  $p at $c (ZFS degrades past 80%)" || echo "ok    $p at $c"; done
        # Unclean boot only matters until every pool has scrubbed clean ("with 0 errors") since it; a scrub that found errors does not count.
        if last -x 2>/dev/null | grep -E "^(reboot|shutdown)" | head -2 | awk "NR==1{r=\$1} NR==2{p=\$1} END{exit !(r==\"reboot\" && p==\"reboot\")}"; then
            boot=$(date -d "$(uptime -s)" +%s); stale=""
            for p in $(zpool list -H -o name); do
                d=$(zpool status "$p" | sed -n "s/.*scan: scrub repaired .* with 0 errors on //p"); t=$(date -d "$d" +%s 2>/dev/null || echo 0)
                [ "$t" -lt "$boot" ] && stale="$stale $p"
            done
            [ -n "$stale" ] && echo "warn  last boot was UNCLEAN (power pulled) and no clean (0-error) scrub since:$stale — scrub from the TrueNAS UI" || echo "info  last boot was unclean, but every pool has scrubbed clean since"
        fi
        zpool status | awk "/pool:/{p=\$2} /scan: scrub/{sub(/.*scan: scrub /,\"\"); print \"info  \" p \": last scrub \" \$0}"' | sed 's/^/  /' | tee /tmp/.fv_zfs
    grep -q FAIL /tmp/.fv_zfs && FIND=1; rm -f /tmp/.fv_zfs
else skip "ZFS"; fi

section "Gatus, Prometheus, Healthchecks (all read on Prime)"
if reach prime; then
    on prime 'curl -s --max-time 10 http://localhost:3001/api/v1/endpoints/statuses' | python3 -c '
import sys, json
d = json.load(sys.stdin); bad = [e for e in d if e["results"] and not e["results"][-1]["success"]]
for e in bad: print("  FAIL  gatus %s / %s" % (e["group"], e["name"]))
print("  %s gatus %d/%d endpoints passing" % ("ok   " if not bad else "---- ", len(d) - len(bad), len(d)))
sys.exit(1 if bad else 0)' || FIND=1
    on prime "curl -s --max-time 10 'http://localhost:9090/api/v1/query?query=up'" | python3 -c '
import sys, json
r = json.load(sys.stdin)["data"]["result"]; down = [x["metric"] for x in r if x["value"][1] == "0"]
for m in down: print("  FAIL  prometheus target down: %s %s" % (m.get("job"), m.get("instance")))
print("  %s prometheus %d/%d targets up" % ("ok   " if not down else "---- ", len(r) - len(down), len(r)))
sys.exit(1 if down else 0)' || FIND=1
    on prime 'python3 -c "
import sqlite3
c = sqlite3.connect(\"file:/mnt/orion/apps-config/healthchecks/config/hc.sqlite?mode=ro\", uri=True)
for n, s, lp in c.execute(\"select name, status, last_ping from api_check order by name\"):
    print((\"ok   \" if s == \"up\" else (\"info \" if s == \"paused\" else \"FAIL \")), \"healthchecks\", n, \"status=\" + s, \"last_ping=\" + str(lp)[:16])
"' | sed 's/^/  /' | tee /tmp/.fv_hc
    if grep -q FAIL /tmp/.fv_hc; then
        FIND=1
        echo "        ⚠️ a backup that ran within minutes of boot can succeed while its ping is lost (see fleet-health)"
    fi
    rm -f /tmp/.fv_hc
else skip "Gatus / Prometheus / Healthchecks"; fi

section "Ingress, DNS, Tailscale"
if reach prime; then
    on prime 'for h in ha.lan.kkasbi.in photos.kkasbi.in hc.krynet.cc; do
        e=$(echo | timeout 5 openssl s_client -connect 127.0.0.1:443 -servername $h 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
        [ -z "$e" ] && { echo "FAIL  cert $h unreadable"; continue; }
        d=$(( ($(date -d "$e" +%s) - $(date +%s)) / 86400 )); [ $d -ge 14 ] && echo "ok    cert $h $d days left" || echo "FAIL  cert $h expires in $d days"; done' \
        | sed 's/^/  /' | tee /tmp/.fv_crt
    grep -q FAIL /tmp/.fv_crt && FIND=1; rm -f /tmp/.fv_crt
else skip "Caddy certs"; fi
if reach legion; then
    on legion 'docker exec tailscale-legion tailscale status --json' | python3 -c '
import sys, json
d = json.load(sys.stdin); want = {"prime-server", "legion-server"}
seen = {d["Self"]["HostName"]: True} | {p["HostName"]: p.get("Online", False) for p in d.get("Peer", {}).values()}
bad = [h for h in sorted(want) if not seen.get(h)]
for h in bad: print("  FAIL  tailscale %s offline" % h)
print("  %s tailscale %d/2 servers online" % ("ok   " if not bad else "---- ", 2 - len(bad)))
sys.exit(1 if bad else 0)' || FIND=1
else skip "Tailscale"; fi
if command -v dig >/dev/null; then
    for s in 192.168.0.100 192.168.0.150; do
        a=$(dig +short +time=3 +tries=2 @"$s" photos.lan.kkasbi.in 2>/dev/null | tail -1)
        g=$(dig +short +time=3 +tries=2 @"$s" google.com 2>/dev/null | tail -1)
        [ "$a" = 192.168.0.100 ] && [ -n "$g" ] && ok "dns $s answers (lan -> $a, public ok)" || bad "dns $s: lan='$a' public='$g'"
    done
else skip "dns (no dig on this machine)"; fi

section "Home Assistant"
TOK="${HA_TOKEN:-$(tr -d '[:space:]' < ~/.ha/token 2>/dev/null)}"
if [ -z "$TOK" ]; then
    skip "HA (no \$HA_TOKEN and no ~/.ha/token on this machine)"
elif ! curl -s -o /dev/null --max-time 8 -w '%{http_code}' -H "Authorization: Bearer $TOK" "$HA_URL/api/" | grep -q 200; then
    bad "HA API not answering 200 at $HA_URL"
else
    curl -s --max-time 15 -H "Authorization: Bearer $TOK" "$HA_URL/api/config/config_entries/entry" | python3 -c '
import sys, json
d = json.load(sys.stdin); notok = [e for e in d if e["state"] != "loaded" and not e.get("disabled_by")]
# Devices that are physically off (wall switch / unplugged). They were already unavailable before the 2026-11 move;
# edit this list when one is powered on or retired, so a NEW failure is never lost in the noise.
KNOWN_OFF = {"Aquaguard Wiz", "WiZ Socket 678FFA", "Tapo P116M 4 P116M", "Tapo P110 3 P110", "Kids Light", "Entrance Light", "Homemate Plug", "Wifi Socket"}
bad = [e for e in notok if e["title"] not in KNOWN_OFF]
for e in bad: print("  FAIL  ha integration %s / %s: %s" % (e["domain"], e["title"], e["state"]))
known = [e for e in notok if e["title"] in KNOWN_OFF]
print("  %s ha %d/%d integrations loaded%s" % ("ok   " if not bad else "---- ", len(d) - len(notok), len(d), (" (+%d known physically-off)" % len(known)) if known else ""))
sys.exit(1 if bad else 0)' || FIND=1
    TPL='{% set p = label_entities("protected") %}{{ states.automation | selectattr("state","eq","on") | list | count }}/{{ states.automation | list | count }}|{{ p | count }}|{{ p | reject("is_state","on") | join(",") }}|{{ label_entities("night_off") | select("is_state","unavailable") | join(",") }}'
    r=$(python3 -c 'import json,sys; print(json.dumps({"template": sys.argv[1]}))' "$TPL" \
        | curl -s --max-time 15 -H "Authorization: Bearer $TOK" -H 'Content-Type: application/json' -d @- "$HA_URL/api/template")
    IFS='|' read -r autos nprot protoff nightun <<<"$r"
    # Some automations are deliberately off (alerts and night cuts), so "all on" is the wrong test. These must be on.
    # The guard is handled separately below: the owner chose to leave it OFF on 2026-11-29, so "off" is a warning,
    # but a MISSING or unavailable guard is still a failure (something is wrong, not decided).
    must_on="morning_restore_everything_at_07_00 light_tv_backlight_follows_the_tv"
    off_must=""
    for a in $must_on; do
        st=$(curl -s --max-time 10 -H "Authorization: Bearer $TOK" "$HA_URL/api/states/automation.$a" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("state","?"))' 2>/dev/null)
        [ "$st" = "on" ] || off_must="$off_must $a=$st"
    done
    guard=$(curl -s --max-time 10 -H "Authorization: Bearer $TOK" "$HA_URL/api/states/automation.guard_a_protected_switch_was_turned_off" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("state","?"))' 2>/dev/null)
    case "$guard" in
        on) ;;
        off) warn "ha guard automation off (owner decision 2026-11-29)" ;;
        *) off_must="$off_must guard_a_protected_switch_was_turned_off=${guard:-?}" ;;
    esac
    [ -z "$off_must" ] && ok "ha required automations on (morning_restore, tv_backlight$([ "$guard" = on ] && echo ', guard')); $autos on in total" || bad "ha required automation(s) NOT on:$off_must"
    # 🔴 protected = the loads that carry the fleet and the fridge. Any of them off is the finding.
    [ -z "$protoff" ] && ok "ha all $nprot protected loads on" || bad "ha protected load(s) NOT on: $protoff"
    [ -z "$nightun" ] && ok "ha night_off loads all reachable" || warn "ha night_off unavailable: $nightun (an upstream switch may simply be off)"
    # emulated_hue binds host_ip only, so localhost is refused.
    n=$(on legion 'curl -s --max-time 5 http://192.168.0.150:8080/api/pi/lights' 2>/dev/null | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))' 2>/dev/null)
    [ -n "$n" ] && [ "$n" -gt 0 ] && ok "emulated_hue (Alexa bridge) exposes $n devices" || bad "emulated_hue not answering — Alexa voice control is down"
fi

section "Fleet Network Throughput & EasyMesh Backhaul"
if reach legion && reach prime; then
    # Legion (Office AX10) to Prime (Corridor BE400) validates the EasyMesh Ethernet backhaul.
    # Healthy Gigabit negotiates at 1000M Full Duplex (>50 MB/s; typically ~110-122 MB/s).
    # 🔴 A 10 MB sample is ~0.09 s at gigabit, so it mostly measured TCP slow start and failed at
    # 45-47 MB/s on a link that measured 115 MB/s both ways. Use 100 MB and take the BEST of two runs
    # (one slow run is noise; two slow runs is a link problem).
    best=0
    for _ in 1 2; do
        s1=$(on legion 'curl -s --max-time 8 -w "%{speed_download}" -o /dev/null "http://192.168.0.100:8992/downloading?size=100000000"' 2>/dev/null || echo 0)
        best=$(python3 -c "print(max(float('${best}'), float('${s1:-0}' or 0)))" 2>/dev/null || echo "$best")
    done
    spd_mb=$(python3 -c "print(round(float('$best') / 1000000, 1))" 2>/dev/null || echo 0)
    # Direction: Legion DOWNLOADS from Prime, so this is Prime -> Legion.
    if python3 -c "import sys; sys.exit(0 if float('$best') > 50000000 else 1)" 2>/dev/null; then
        ok "Prime -> Legion backhaul throughput: ${spd_mb} MB/s (wire-speed Gigabit)"
    else
        bad "Prime -> Legion backhaul throughput degraded: ${spd_mb} MB/s (<50 MB/s / 400 Mbps) — check EasyMesh link speed / Ethernet backhaul cable"
    fi
    # Reverse direction (Legion -> Prime): three 25 MB POSTs to OpenSpeedTest, averaged. nginx there
    # answers 413 above ~30 MB, so do not raise the size.
    up_sum=0
    for _ in 1 2 3; do
        u1=$(on legion 'head -c 25000000 /dev/zero | curl -s --max-time 8 -X POST --data-binary @- -w "%{speed_upload}" -o /dev/null "http://192.168.0.100:8992/upload"' 2>/dev/null || echo 0)
        up_sum=$(python3 -c "print(float('${up_sum}') + float('${u1:-0}' or 0))" 2>/dev/null || echo "$up_sum")
    done
    up_avg=$(python3 -c "print(float('$up_sum') / 3)" 2>/dev/null || echo 0)
    up_mb=$(python3 -c "print(round(float('$up_avg') / 1000000, 1))" 2>/dev/null || echo 0)
    if python3 -c "import sys; sys.exit(0 if float('$up_avg') > 50000000 else 1)" 2>/dev/null; then
        ok "Legion -> Prime backhaul throughput: ${up_mb} MB/s (wire-speed Gigabit)"
    else
        bad "Legion -> Prime backhaul throughput degraded: ${up_mb} MB/s (<50 MB/s / 400 Mbps) — check EasyMesh link speed / Ethernet backhaul cable"
    fi
else skip "Backhaul throughput check (Legion or Prime unreachable)"; fi

section "Gluetun VPN, Downloader & Request Pipeline"
if reach prime; then
    qb_http=$(curl -s -o /dev/null --max-time 4 -w '%{http_code}' "http://192.168.0.100:8080/")
    if [ "$qb_http" = "200" ] || [ "$qb_http" = "403" ]; then
        ok "qBittorrent WebUI responding through Gluetun (HTTP $qb_http)"
    else
        bad "qBittorrent WebUI not responding through Gluetun (HTTP $qb_http)"
    fi

    seerr_ver=$(curl -s --max-time 4 "http://192.168.0.100:5055/api/v1/status" 2>/dev/null | python3 -c 'import sys, json; print(json.load(sys.stdin).get("version", ""))' 2>/dev/null || echo "")
    if [ -n "$seerr_ver" ]; then
        ok "Seerr API responding through Gluetun (v$seerr_ver)"
    else
        bad "Seerr API not responding through Gluetun (timeout or failure)"
    fi
else skip "Gluetun / qBittorrent / Seerr check (Prime unreachable)"; fi

section "Result"
if [ $FIND = 0 ] && [ $UNCHECKED = 0 ]; then echo "  HEALTHY — every check ran and passed"; exit 0; fi
[ $FIND = 1 ] && echo "  FINDINGS — see FAIL lines above"
[ $UNCHECKED = 1 ] && echo "  INCOMPLETE — SKIP lines above were not checked; do not read them as passing"
[ $FIND = 1 ] && exit 1; exit 2
