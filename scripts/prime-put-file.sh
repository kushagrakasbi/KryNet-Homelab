#!/usr/bin/env bash
# Usage: scripts/prime-put-file.sh <local-file> <absolute-path-on-prime> [owner_uid:gid, default 568:568]
# WHY: truenas_admin cannot write /mnt/*/apps*; docker needs sudo on Prime. Portainer's API can run a
# container that bind-mounts the target dir. The file is overwritten IN PLACE (same inode), so a
# single-file bind mount such as Caddy's sees the change. A timestamped .bak is kept next to it.
set -euo pipefail
src="$1"; dst="$2"; own="${3:-568:568}"
TOKEN="$(tr -d '[:space:]' < ~/.portainer/prime_token)"
API="https://192.168.0.100:9443/api/endpoints/2/docker"
dir="$(dirname "$dst")"
B64="$(base64 < "$src" | tr -d '\n')"
body="$(jq -n --arg b "$B64" --arg d "$dst" --arg dir "$dir" --arg own "$own" '{
  Image: "alpine:latest",
  Env: ["B=" + $b, "D=/h" + $d, "O=" + $own],
  Cmd: ["sh","-c","set -e; [ -f \"$D\" ] && cp -p \"$D\" \"$D.bak-$(date +%Y%m%dT%H%M%S)\"; echo \"$B\" | base64 -d > \"$D\"; chown \"$O\" \"$D\"; wc -c \"$D\""],
  HostConfig: {Binds: [$dir + ":/h" + $dir]}
}')"
CID="$(curl -sk -X POST -H "X-API-Key: $TOKEN" -H 'Content-Type: application/json' -d "$body" "$API/containers/create" | jq -r .Id)"
curl -sk -X POST -H "X-API-Key: $TOKEN" "$API/containers/$CID/start" >/dev/null
rc="$(curl -sk -X POST -H "X-API-Key: $TOKEN" "$API/containers/$CID/wait" | jq -r .StatusCode)"
curl -sk -H "X-API-Key: $TOKEN" "$API/containers/$CID/logs?stdout=1&stderr=1" | LC_ALL=C tr -cd '\11\12\15\40-\176'; echo
curl -sk -X DELETE -H "X-API-Key: $TOKEN" "$API/containers/$CID" >/dev/null
[ "$rc" = "0" ] || { echo "prime-put-file FAILED rc=$rc" >&2; exit 1; }
