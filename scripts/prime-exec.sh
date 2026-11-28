#!/usr/bin/env bash
# Usage: scripts/prime-exec.sh <container> <cmd> [args...]
# WHY: docker on Prime needs sudo; Portainer's Docker API proxy (endpoint 2) does not. Prints the
# command output (control bytes of Docker's multiplexed stream stripped) then "exit=<code>".
# Example: scripts/prime-exec.sh caddy caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
set -euo pipefail
c="$1"; shift
T="$(tr -d '[:space:]' < ~/.portainer/prime_token)"
A="https://192.168.0.100:9443/api/endpoints/2/docker"
E="$(curl -sk -X POST -H "X-API-Key: $T" -H 'Content-Type: application/json' \
    -d "$(jq -n '{AttachStdout:true,AttachStderr:true,Cmd:$ARGS.positional}' --args -- "$@")" \
    "$A/containers/$c/exec" | jq -r .Id)"
curl -sk -X POST -H "X-API-Key: $T" -H 'Content-Type: application/json' -d '{"Detach":false,"Tty":false}' \
    "$A/exec/$E/start" | LC_ALL=C tr -cd '\11\12\15\40-\176'; echo
# `--` ends jq's options so a short flag in the remote command (sh -c) is not eaten by jq.
# Return the command's own exit code so callers can gate on it (e.g. `caddy validate && caddy reload`).
rc="$(curl -sk -H "X-API-Key: $T" "$A/exec/$E/json" | jq -r '.ExitCode')"
echo "exit=$rc"
exit "$rc"
