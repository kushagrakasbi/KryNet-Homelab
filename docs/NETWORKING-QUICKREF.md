# 🌐 KryNet Networking Quick Reference

> ### 📝 Updated 2026-11-28 — two-node fleet
> Agni (`192.168.0.200`) is retired. The diagram below that shows Agni as the network core is **historical**: Prime is the core (Caddy, AdGuard primary, monitoring) and Legion
> runs Home Assistant and the AdGuard secondary. Current facts: `docs/networking.md` (top banner) and `docs/handoff/HANDOFF.md`.

**One-Page Guide for Common Networking Tasks**

---

## 🗺️ Network Topology

```
                    ┌─────────────────┐
                    │    INTERNET     │
                    └────────┬────────┘
                             │
              ┌──────────────┼──────────────┐
              │              │              │
       ┌──────▼──────┐ ┌─────▼─────┐ ┌──────▼──────┐
       │ Cloudflare  │ │ Tailscale │ │   Router    │
       │   Tunnel    │ │    VPN    │ │   (Home)    │
       └──────┬──────┘ └─────┬─────┘ └──────┬──────┘
              │              │              │
              └──────────────┼──────────────┘
                             │
              ╔══════════════▼══════════════╗
              ║      🔥 AGNI SERVER         ║
              ║       192.168.0.200         ║
              ║                             ║
              ║   Caddy ↔ Cloudflared       ║
              ║   AdGuard (Primary)         ║
              ║   AdGuard Home Sync         ║
              ║   Tailscale                 ║
              ╚══════════════╦══════════════╝
                             ║
              ╔══════════════▼══════════════╗
              ║      🌟 PRIME SERVER        ║
              ║       192.168.0.100         ║
              ║                             ║
              ║   AdGuard (Secondary)       ║
              ║   All Services              ║
              ╚═════════════════════════════╝
```

---

## 🔗 Access Domains

### Public Access (Cloudflare Tunnel + OAuth)

| Service | URL |
|---------|-----|
| Dashboard (Homepage) | `https://home.lan.kkasbi.in` |
| Dashboard (KryDash, live health, PWA) | `https://dash.lan.kkasbi.in` (was a Homepage alias until 2026-11-29) |
| Photos | `https://photos.lan.kkasbi.in` |
| Media | `https://media.lan.kkasbi.in` |
| Requests | `https://request.lan.kkasbi.in` |
| Status | `https://status.lan.kkasbi.in` |

### Internal/VPN Access (No Auth Proxy)

| Service | URL |
|---------|-----|
| TrueNAS | `https://server.lan.kkasbi.in` |
| Portainer (Prime) | `https://portainer.lan.kkasbi.in` |
| Portainer (legacy alias → the same Prime Portainer) | `https://portainer2.lan.kkasbi.in` |
| Logs (Prime) | `https://logs.lan.kkasbi.in` |

---

## 🚦 Traffic Flow Summary

| From | To | Path |
|------|----|------|
| Home LAN | Service | DNS → 192.168.0.100/200 → Caddy → Service |
| Remote (Public) | Service | Cloudflare → Tunnel → Agni → Caddy → Service |
| Remote (VPN) | Service | Tailscale → P2P → Caddy → Service |
| Service to Service | Backend | Docker network (kry_net) |

---

## 🔧 Common Operations

### Check DNS Resolution

```bash
# From LAN (should return local IP)
nslookup photos.lan.kkasbi.in 192.168.0.100      # Prime primary; Legion secondary is 192.168.0.150

# From external (should return Cloudflare IP)
nslookup photos.lan.kkasbi.in 1.1.1.1
```

### Restart Reverse Proxy

```bash
# Caddy runs on Prime. Prefer a validated reload (no restart): see "Reload Caddyfile" below.
# If a restart is really needed (docker needs sudo on Prime, so use Portainer):
T=$(tr -d '[:space:]' < ~/.portainer/prime_token)
curl -sk -X POST -H "X-API-Key: $T" https://192.168.0.100:9443/api/endpoints/2/docker/containers/caddy/restart
curl -sk -H "X-API-Key: $T" "https://192.168.0.100:9443/api/endpoints/2/docker/containers/caddy/logs?stdout=1&stderr=1&tail=20" | LC_ALL=C tr -cd '[:print:]\n'
```

### Check Tunnel Status

There is **no tunnel**: Cloudflare ingress was retired and `cloudflared` no longer runs. Off-LAN access is Tailscale only (`tailscale status`).

### Check VPN Status

```bash
# From the Mac:  tailscale status
# On Legion:
ssh legion docker exec tailscale-legion tailscale status
# (Prime's tailscale runs in a TrueNAS app: use Portainer or `tailscale status` from any tailnet host; expect prime-server + legion-server active)
```

### Reload Caddyfile

```bash
# Caddy runs on Prime; docker needs sudo there, so use the Portainer helper (validate FIRST, then reload):
scripts/prime-exec.sh caddy caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
scripts/prime-exec.sh caddy caddy reload   --config /etc/caddy/Caddyfile --adapter caddyfile
```

---

## 📊 Key Ports

### Core services — now on Prime (192.168.0.100); Home Assistant on Legion (192.168.0.150)

| Port | Service | Host |
|------|---------|------|
| 53 | AdGuard DNS (primary; Legion `.150:53` is the secondary) | Prime |
| 80/443 | Caddy | Prime |
| 3000 | Grafana | Prime |
| 3001 | Gatus | Prime |
| 8123 | Home Assistant | **Legion** |
| 9090 | Prometheus | Prime |

### Prime (192.168.0.100)

| Port | Service |
|------|---------|
| 53 | AdGuard DNS |
| 88 | TrueNAS UI |
| 2283 | Immich |
| 8096 | Jellyfin |
| 8989 | Sonarr |
| 7878 | Radarr |

---

## 🛠️ Troubleshooting

### Service Not Reachable

1. **Check Caddy:** `scripts/prime-exec.sh caddy caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile` (docker on Prime needs sudo; logs via Dozzle `logs.lan.kkasbi.in`)
2. **Check DNS:** `nslookup <domain> 192.168.0.100` and `192.168.0.150`
3. **Check container:** `docker ps | grep <service>`

### Slow Tunnel Performance

1. Use Tailscale VPN for large transfers
2. Check home upload speed: `speedtest-cli`
3. For media, use LAN URL when at home

### DNS Not Working

1. Check AdGuard: `docker ps | grep adguard`
2. Verify router DHCP DNS settings
3. Check AdGuard Sync status

---

## 📁 Config File Locations

| File | Path | Server |
|------|------|--------|
| Caddyfile | `/mnt/andromeda/apps/caddy/Caddyfile` | Prime |
| AdGuard Config | `/mnt/orion/apps-config/adguardhome/conf/` | Prime (origin) |
| AdGuard Config | `/home/legion/apps/docker/adguard/conf/` | Legion (synced replica) |
| Prometheus | `/mnt/andromeda/apps/prometheus/config/` | Prime |
| Home Assistant | `/home/legion/apps/docker/ha/config/` | Legion |

---

## 📖 Full Documentation

| Document | Description |
|----------|-------------|
| [networking.md](networking.md) | Complete networking deep dive |
| [AGNI-SERVER.md](AGNI-SERVER.md) | Agni server documentation |
| [PRIME-SERVER.md](PRIME-SERVER.md) | Prime server documentation |

---

**Last Updated:** February 2026
