# 🔥 Agni Server Documentation

> ### 🔴 RETIRED — historical document (2026-11-28)
> Agni was retired in the 2026-11 two-node consolidation (its boot SSD went read-only on 2026-11-23). Its workloads moved: ingress, DNS, Vaultwarden, monitoring →
> **Prime**; Home Assistant, Matter, secondary DNS → **Legion**. Final data copy: pCloud `Backups/Krynet-Agni-final-20261128`. This file is kept for history; do not
> follow its commands. See `docs/handoff/HANDOFF.md` and `AGENTS.md`.
> **If Agni comes back** (new SSD): [`docs/plans/2026-11-AGNI-RETURN-PLAN.md`](plans/2026-11-AGNI-RETURN-PLAN.md).

**KryNet Network Core | Ubuntu Server | 192.168.0.200**

Agni serves as the **network backbone** of the KryNet Homelab, handling all traffic routing, DNS resolution, VPN connectivity, monitoring, and home automation.

---

## 📋 Table of Contents

1. [Server Overview](#server-overview)
2. [Hardware Specifications](#hardware-specifications)
3. [Service Architecture](#service-architecture)
4. [Network Stack](#network-stack)
5. [Monitoring Stack](#monitoring-stack)
6. [Home Automation](#home-automation)
7. [Backup Configuration](#backup-configuration)
8. [Configuration Files](#configuration-files)
9. [Maintenance & Operations](#maintenance--operations)

---

## 🎯 Server Overview

### Role in KryNet Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         INTERNET                                 │
└────────────────┬────────────────────────────────────────────────┘
                 │
    ┌────────────▼────────────┐
    │    Cloudflare Edge      │
    │   (Zero Trust Access)   │
    └────────────┬────────────┘
                 │ Encrypted Tunnel
    ╔════════════▼════════════╗
    ║     🔥 AGNI SERVER      ║
    ║    (Network Core)       ║
    ║                         ║
    ║  • Caddy Reverse Proxy  ║
    ║  • Cloudflared Tunnel   ║
    ║  • AdGuard DNS          ║
    ║  • Tailscale VPN        ║
    ║  • Monitoring Hub       ║
    ╚═══════════╦═════════════╝
                ║
    ┌───────────▼───────────┐
    │   Home LAN (0.0/24)   │
    │     192.168.0.x       │
    └───────────┬───────────┘
                │
    ┌───────────▼───────────┐
    │     PRIME SERVER      │
    │   (192.168.0.100)     │
    │  TrueNAS + Services   │
    └───────────────────────┘
```

### Why Agni Exists

**Problem Solved:** Single point of failure if Prime goes down for maintenance.

| Scenario | Without Agni | With Agni |
|----------|--------------|-----------|
| Prime reboot | All services offline | DNS + VPN + Monitoring continues |
| DNS resolution | Fails completely | Secondary DNS available |
| External access | Tunnel offline | Tunnel remains active |
| Alerting | No notifications | Gotify sends alerts |

---

## 🖥️ Hardware Specifications

| Component | Specification |
|-----------|---------------|
| **Device** | SkullSaints Agni Mini PC |
| **OS** | Ubuntu Server 24.04 LTS |
| **RAM** | 16GB DDR5 |
| **Storage** | 512GB NVMe SSD |
| **Network** | 1Gbps Ethernet |
| **IP Address** | 192.168.0.200 (Static) |
| **Power Draw** | ~15W idle |
| **Location** | Near router for network reliability |

---

## 🏗️ Service Architecture

### Docker Configuration

**Base Path:** `/home/agni/apps/docker/`  
**Network:** `agni_net` (external Docker network)  
**Environment:** `stack.env` with variables

### Stack Files

| Stack File | Services | Purpose |
|------------|----------|---------|
| `caddy-stack.yml` | Caddy | Reverse proxy with Cloudflare DNS |
| `cloudflared-stack.yml` | cloudflared | Cloudflare tunnel connector |
| `adguard-stack.yml` | AdGuard Home, AdGuard Sync | DNS resolution + ad blocking |
| `tailscale.yml` | Tailscale | Mesh VPN with subnet routing |
| `monitoring-stack.yml` | Prometheus, Grafana, Gotify, Gatus, Healthchecks, Node-exporter, cAdvisor, Dozzle | Full monitoring suite |
| `homeassistant.yml` | Home Assistant | Smart home automation |
| `dashboard-stack.yml` | Homepage | Dashboard interface |
| `rclone-stack.yml` | Rclone | Cloud backup to pCloud |
| `copyparty-stack.yml` | CopyParty | File server |
| `openspeedtest.yml` | OpenSpeedTest | Network speed testing |

---

## 🌐 Network Stack

### Caddy Reverse Proxy

**Image:** `caddy-cloudflare:local` (custom build with Cloudflare DNS module)  
**Network Mode:** Host  
**Port:** 80, 443 (HTTP/HTTPS)

**Caddyfile Location:** `/home/agni/apps/docker/caddy/Caddyfile`

**Domains Served:**
- `*.krynet.cc` - Retained alias for mobile apps. 🔴 **No longer publicly reachable** — the Cloudflare tunnel was disabled deliberately; off-LAN access is Tailscale-only
- `*.lan.kkasbi.in` - Internal LAN access

**Local Services Proxied:**

| Subdomain | Service | Port |
|-----------|---------|------|
| `home.lan.kkasbi.in` | Homepage Dashboard | 3075 |
| `status.lan.kkasbi.in` | Gatus Status Page | 3001 |
| `grafana.lan.kkasbi.in` | Grafana Dashboards | 3000 |
| `notify.lan.kkasbi.in` | Gotify Notifications | 8089 |
| `hc.lan.kkasbi.in` | Healthchecks | 8000 |
| `prom.lan.kkasbi.in` | Prometheus | 9090 |
| `ha.lan.kkasbi.in` | Home Assistant | 8123 |
| `adguard2.lan.kkasbi.in` | AdGuard Home (Agni) | 7000 |
| `adsync.lan.kkasbi.in` | AdGuard Sync | 8082 |
| `portainer2.lan.kkasbi.in` | Portainer (Agni) | 9443 |
| `logs2.lan.kkasbi.in` | Dozzle Logs | 8088 |
| `ospt2.lan.kkasbi.in` | OpenSpeedTest | 8092 |
| `file.lan.kkasbi.in` | CopyParty | 3923 |

**Remote Services (Prime) Proxied:**

| Subdomain | Service | Target |
|-----------|---------|--------|
| `server.lan.kkasbi.in` | TrueNAS UI | 192.168.0.100:88 |
| `photos.lan.kkasbi.in` | Immich | 192.168.0.100:2283 |
| `media.lan.kkasbi.in` | Jellyfin | 192.168.0.100:8096 |
| `request.lan.kkasbi.in` | Jellyseerr | 192.168.0.100:5055 |
| And 15+ more... | | |

---

### Cloudflared Tunnel (ARCHIVED / DECOMMISSIONED - Path B)

**Status:** ⚪ Inactive / Archived in `stacks/agni/cloudflared-stack.yml`  
**Current Architecture:** 100% Private Zero-Trust WireGuard Mesh via **Tailscale** (`100.89.216.106`) with AdGuard Home split-horizon DNS.

> [!NOTE]
> Public ingress via Cloudflare Tunnels was decommissioned in August 2026 to eliminate the public attack surface and bypass Cloudflare 100MB body size upload limits. Public access can be re-enabled for temporary guest sharing by deploying `stacks/agni/cloudflared-stack.yml` in Portainer.

---

### AdGuard Home (Primary DNS)

**Primary:** Agni (192.168.0.200) ← This instance  
**Secondary:** Prime (192.168.0.100)

**Ports:**
| Port | Protocol | Purpose |
|------|----------|---------|
| 53 | TCP/UDP | DNS |
| 7000 | TCP | Web UI |
| 7001 | TCP | Initial Setup |
| 8444 | TCP/UDP | DNS-over-HTTPS |
| 854 | TCP | DNS-over-TLS |
| 785, 8854 | UDP | DNS-over-QUIC |

**DNS Rewrites (Split-Horizon):**
All `*.krynet.cc` and `*.lan.kkasbi.in` domains rewrite to local IPs when on LAN.

**AdGuard Home Sync (Origin on Agni):**

AdGuard Home Sync runs on Agni and syncs the primary Agni configuration to the secondary instance on Prime.

```yaml
# Syncs configuration from Agni (origin) to Prime (replica)
services:
  adguardhome-sync:
    image: lscr.io/linuxserver/adguardhome-sync:latest
    ports:
      - "8082:8080"
    volumes:
      - /home/agni/apps/docker/adguard-sync:/config
```

**Sync Configuration:**
```yaml
# adguardhome-sync.yaml
origin:
  url: http://192.168.0.200:7000  # Agni (Primary)
  username: admin
  password: ${ADGUARD_PASSWORD}

replicas:
  - url: http://192.168.0.100:7000  # Prime (Secondary)
    username: admin
    password: ${ADGUARD_PASSWORD}

sync:
  dns_rewrites: true
  filters: true
  clients: true
  settings: true

interval: 5m
```

---

### Tailscale VPN

**Hostname:** `agni-server`  
**Network Mode:** Host
**Capabilities:** NET_ADMIN, NET_RAW

```yaml
services:
  tailscale:
    image: tailscale/tailscale:latest
    container_name: tailscale-agni
    network_mode: host
    cap_add:
      - NET_ADMIN
      - NET_RAW
    volumes:
      - /home/agni/apps/docker/tailscale:/var/lib/tailscale
      - /dev/net/tun:/dev/net/tun
    environment:
      - TS_AUTHKEY=${TS_AUTHKEY}
      - TS_HOSTNAME=agni-server
      - TS_STATE_DIR=/var/lib/tailscale
      - TS_EXTRA_ARGS=--advertise-exit-node --advertise-routes=192.168.0.0/24
```

**Features Enabled:**
- Exit node (route all traffic through home)
- Subnet routing (192.168.0.0/24)
- Backup VPN access if Prime is down

---

## 📊 Monitoring Stack

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    AGNI MONITORING HUB                       │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│   ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    │
│   │   Gatus     │    │  Grafana    │    │   Gotify    │    │
│   │ Status Page │    │ Dashboards  │    │Notifications│    │
│   │   :3001     │    │   :3000     │    │   :8089     │    │
│   └──────┬──────┘    └──────┬──────┘    └──────┬──────┘    │
│          │                  │                   │           │
│          └──────────────────┼───────────────────┘           │
│                             │                               │
│                    ┌────────▼────────┐                      │
│                    │   Prometheus    │                      │
│                    │  Metrics Store  │                      │
│                    │     :9090       │                      │
│                    └────────┬────────┘                      │
│                             │                               │
│          ┌──────────────────┼──────────────────┐            │
│          │                  │                  │            │
│   ┌──────▼──────┐    ┌──────▼──────┐    ┌──────▼──────┐    │
│   │Node Exporter│    │  cAdvisor   │    │Prime Sensors│    │
│   │Host Metrics │    │Docker Stats │    │  (Remote)   │    │
│   │   :9100     │    │   :8087     │    │   :9100     │    │
│   └─────────────┘    └─────────────┘    └─────────────┘    │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Service Details

#### Gatus (Status Page)
**Port:** 3001  
**Access:** `https://status.lan.kkasbi.in`

Monitors all services with health checks:
- HTTP/HTTPS endpoint checks
- Response time tracking
- Uptime percentages
- Alert integration

#### Grafana (Dashboards)
**Port:** 3000  
**Access:** `https://grafana.lan.kkasbi.in`
**Default Credentials:** admin/admin (change on first login)

Dashboards:
- Node overview (CPU, RAM, Disk)
- Docker container metrics
- Network throughput
- ZFS pool statistics (from Prime)

#### Gotify (Push Notifications)
**Port:** 8089  
**Access:** `https://notify.lan.kkasbi.in`

Sends push notifications for:
- Service down alerts
- Backup completion/failure
- Security events
- System warnings

#### Prometheus (Metrics Database)
**Port:** 9090  
**Access:** `https://prom.lan.kkasbi.in`
**Retention:** 30 days

Scrape targets:
- Agni node-exporter (localhost:9100)
- Agni cAdvisor (localhost:8087)
- Prime node-exporter (192.168.0.100:9100)
- Prime cAdvisor (192.168.0.100:8087)

#### Healthchecks ("Dead Man's Switch")
**Port:** 8000  
**Access:** `https://hc.lan.kkasbi.in`

Monitors scheduled tasks:
- Backup jobs ping on completion
- If no ping received, alert triggered
- Prevents silent failures

#### Dozzle (Log Viewer)
**Port:** 8088  
**Access:** `https://logs2.lan.kkasbi.in`

Real-time container log streaming for Agni containers.

---

## 🏠 Home Automation (Local-First & AI-Ready)

### Home Assistant Core (2026.8+)

**Port:** 8123  
**Access:** `https://ha.lan.kkasbi.in` (Caddy reverse proxy) & `http://192.168.0.200:8123`  
**Network Mode:** Host (for mDNS / SSDP / UPnP device discovery)  
**Database:** SQLite with 10-day auto-purge retention

```yaml
services:
  homeassistant:
    image: ghcr.io/home-assistant/home-assistant:stable
    container_name: homeassistant
    network_mode: host
    cap_add:
      - NET_ADMIN
      - NET_RAW
    volumes:
      - /home/agni/apps/docker/ha/config:/config
      - /etc/localtime:/etc/localtime:ro
      - /run/dbus:/run/dbus:ro
    restart: unless-stopped
```

### Smart Home Architecture & Connected Ecosystem
- **🎥 Tapo C200 / C210 Cameras (Sub-Second WebRTC):**
  - Direct RTSP stream proxying via `go2rtc` (`/config/go2rtc.yaml`) for Bedroom, Kids Room, and Hallway cameras.
  - Sub-second (<0.5s) live view streaming in Lovelace and video feeds ready for Legion GPU AI offload (RTX 3060 CUDA).
- **⚡ Tapo P110 Plugs & Energy Intelligence:**
  - 100% Local KLAP AES control (<20ms response time).
  - Indian tariff integration (₹7.50 / unit, INR) configured in Energy Dashboard.
  - Smart automations: Fridge Failure Sentinel (alerts if 0W for >30m) & Smart Charger Auto-Cutoff (<2.5W for 15m).
  - Virtual load metering via `powercalc` for WiZ lights and Sony Bravia TV standby.
- **💡 WiZ Tunable Lighting & Circadian Rhythm:**
  - Direct local UDP (port 38899) control with static router reservations.
  - Circadian rhythm shifting via `adaptive_lighting` (2700K sunset amber to 6500K noon daylight).
- **🗣️ Amazon Alexa Voice & Matter Bridge:**
  - Native TTS broadcast announcements across all Echo speakers (`notify.all_alexa_speakers_announce`).
- **📱 Family Presence & Archer BE400 Telemetry:**
  - Instant Wi-Fi client association tracking for family smartphones (`S26U`, `iPhone 17PM`, `OnePlus 12`).
  - Gateway bandwidth monitoring and auto-arm energy saving when away.

### Fleet Autonomous Agent Tooling
```bash
# Query smart home status and API health
./scripts/ha-helper.sh status

# View live appliance power draw (W) and kWh energy telemetry
./scripts/ha-helper.sh energy

# Check camera streaming and WebRTC state
./scripts/ha-helper.sh cameras

# Verify family device presence and router gateway
./scripts/ha-helper.sh presence

# Validate YAML configuration on Agni
./scripts/ha-helper.sh validate

# Zero-downtime YAML reload
./scripts/ha-helper.sh reload
```

---

## 💾 Backup Configuration

### Rclone to pCloud

**Schedule:** Every 12 hours  
**Target:** `pcloud:Backups/Krynet-Agni`  
**Healthcheck:** Pings `hc.lan.kkasbi.in` on success/failure

**What's Backed Up:**
- All Docker container configs (`/home/agni/apps/docker/`)

**Exclusions:**
- Git directories
- Log files
- Temporary files
- Socket files
- Database WAL files
- Cache directories

```bash
# Manual backup trigger
docker exec backup-agni rclone sync /data pcloud:Backups/Krynet-Agni --verbose
```

---

## 📁 Configuration Files

### Directory Structure

```
/home/agni/
└── apps/
    └── docker/
        ├── .env                    # Environment variables
        ├── stack.env               # Stack-specific env
        ├── adguard/
        │   ├── work/               # Runtime data
        │   └── conf/               # Configuration
        ├── adguard-sync/
        │   └── adguardhome-sync.yaml
        ├── caddy/
        │   ├── Caddyfile           # Reverse proxy config
        │   ├── data/               # Certificates
        │   └── config/             # Runtime config
        ├── cloudflared/
        │   └── [token stored in env]
        ├── gatus/
        │   └── config/
        │       └── config.yaml     # Health check definitions
        ├── gotify/
        │   └── data/               # Notification database
        ├── grafana/
        │   └── data/               # Dashboards, plugins
        ├── ha/
        │   └── config/             # Home Assistant config
        ├── healthchecks/
        │   ├── config/
        │   └── data/
        ├── homepage/
        │   ├── services.yaml
        │   ├── settings.yaml
        │   └── images/
        ├── prometheus/
        │   ├── config/
        │   │   └── prometheus.yml  # Scrape config
        │   └── data/               # Metrics database
        ├── rclone/
        │   └── config/
        │       └── rclone.conf     # Remote config
        └── tailscale/              # VPN state
```

### Environment Variables (.env.example)

```bash
# Cloudflare API Token (for DNS-01 challenge)
CLOUDFLARE_API_TOKEN=your_cloudflare_api_token_here

# Tailscale Auth Key (ephemeral or reusable)
TS_AUTHKEY=your_tailscale_auth_key_here

# AdGuard Home Passwords (for sync)
ADGUARD_PRIME_PASSWORD=your_prime_adguard_password
ADGUARD_AGNI_PASSWORD=your_agni_adguard_password

# User/Group IDs
PUID=1000
PGID=1000
TZ=Asia/Kolkata

# Cloudflare Tunnel Token
CF_TOKEN=your_cloudflare_tunnel_token

# Docker config path
DOCKER_CONFIG_PATH=/home/agni/apps/docker

# Admin passwords
GOTIFY_ADMIN_PASS=your_admin_password
```

---

## 🔧 Maintenance & Operations

### Common Commands

```bash
# Check all container status
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

# View container logs
docker logs -f caddy
docker logs -f cloudflared
docker logs -f adguardhome

# Restart a service
docker restart caddy

# Update all containers
docker compose -f /home/agni/apps/docker/[stack].yml pull
docker compose -f /home/agni/apps/docker/[stack].yml up -d

# Check Tailscale status
docker exec tailscale-agni tailscale status

# Test DNS resolution
nslookup photos.lan.kkasbi.in 192.168.0.200

# Check Caddy certificates
docker exec caddy caddy list-certificates
```

### Troubleshooting

#### Tunnel Not Connecting
```bash
docker logs cloudflared
# Look for authentication errors
# Verify CF_TOKEN in stack.env
docker restart cloudflared
```

#### DNS Not Resolving
```bash
# Check AdGuard is running
docker ps | grep adguard
# Check upstream DNS in AdGuard UI
# Verify DNS rewrites are configured
```

#### Services Unreachable
```bash
# Check Caddy is running
docker logs caddy --tail 50
# Verify Caddyfile syntax
docker exec caddy caddy validate --config /etc/caddy/Caddyfile
# Reload config
docker exec caddy caddy reload --config /etc/caddy/Caddyfile
```

#### Tailscale Not Connecting
```bash
docker exec tailscale-agni tailscale status
# If expired, regenerate auth key in Tailscale admin
# Update TS_AUTHKEY in stack.env
docker restart tailscale-agni
```

### Backup Verification

```bash
# Check last backup status
docker logs backup-agni --tail 20

# Manual backup test
docker exec backup-agni rclone ls pcloud:Backups/Krynet-Agni --max-depth 1

# Verify healthcheck received
# Check hc.lan.kkasbi.in for backup job status
```

---

## 📊 Port Reference

| Port | Service | Protocol |
|------|---------|----------|
| 53 | AdGuard DNS | TCP/UDP |
| 80 | Caddy HTTP | TCP |
| 443 | Caddy HTTPS | TCP |
| 854 | AdGuard DoT | TCP |
| 785 | AdGuard DoQ | UDP |
| 3000 | Grafana | TCP |
| 3001 | Gatus | TCP |
| 3075 | Homepage | TCP |
| 3923 | CopyParty | TCP |
| 7000 | AdGuard Web UI | TCP |
| 7001 | AdGuard Setup | TCP |
| 8000 | Healthchecks | TCP |
| 8082 | AdGuard Sync | TCP |
| 8087 | cAdvisor | TCP |
| 8088 | Dozzle | TCP |
| 8089 | Gotify | TCP |
| 8092 | OpenSpeedTest HTTP | TCP |
| 8093 | OpenSpeedTest HTTPS | TCP |
| 8123 | Home Assistant | TCP |
| 8444 | AdGuard DoH | TCP/UDP |
| 8854 | AdGuard DoQ Alt | UDP |
| 9090 | Prometheus | TCP |
| 9100 | Node Exporter | TCP |
| 9443 | Portainer HTTPS | TCP |

---

**Last Updated:** February 2026  
**Server IP:** 192.168.0.200  
**Hostname:** agni-server  
**Services:** 15+ containers  
**Role:** Network Core + Monitoring Hub
