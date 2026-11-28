# 🌌 KryNet Homelab: 2-Node Private Cloud with GPU-Accelerated Services

**Architected for Resilience | Powered by ZFS | Accelerated by CUDA | Managed by Agentic AI**

<p align="center">
  <img src="https://img.shields.io/badge/Architecture-2--Node_Cluster-blue?style=for-the-badge&logo=server" alt="Cluster Architecture"/>
  <img src="https://img.shields.io/badge/TrueNAS_SCALE-25.04-0078D7?style=for-the-badge&logo=truenas" alt="TrueNAS SCALE"/>
  <img src="https://img.shields.io/badge/GPU-NVIDIA_RTX_3060_CUDA-76B900?style=for-the-badge&logo=nvidia" alt="NVIDIA GPU"/>
  <img src="https://img.shields.io/badge/Docker-60%2B_Containers-2496ED?style=for-the-badge&logo=docker" alt="Docker"/>
  <img src="https://img.shields.io/badge/Storage-12TB_Raw_ZFS_(Mirrored)-green?style=for-the-badge&logo=zfs" alt="Storage"/>
  <img src="https://img.shields.io/badge/Control_Plane-Agentic_AI_(Claude_Code_/_OpenCode_/_Antigravity)-8A2BE2?style=for-the-badge&logo=robot" alt="Agentic AI"/>
</p>

A production-grade private cloud serving a multi-user household. This repository is a **sanitized public mirror** of the maintainer's private infrastructure repository: it documents the hardware, software, zero-trust networking, container architecture and the agentic-AI operating model. Secrets live only in Portainer stack environments and are never committed (stacks use `${VAR}` references).

> **2026-11 consolidation:** the fleet went from three nodes to **two**. The third node (Agni) was retired when its boot SSD started failing, and its services moved to **Prime** (ingress, DNS, vault, monitoring) and **Legion** (Home Assistant, secondary DNS, GPU work). Its manual and stacks are kept as history, and [a plan](docs/plans/2026-11-AGNI-RETURN-PLAN.md) describes bringing it back after an SSD replacement.

---

## 🗺️ Quick Navigation

| Document | Scope & Purpose |
| :--- | :--- |
| [**🌟 Prime Server Manual**](docs/PRIME-SERVER.md) | The core node: TrueNAS SCALE, ZFS pools, Caddy ingress, AdGuard primary, Vaultwarden, monitoring, Immich, media pipeline |
| [**⚡ Legion Server Manual**](docs/LEGION-SERVER.md) | Home Assistant + Matter, AdGuard secondary, RTX 3060 CUDA workloads (Immich ML, Frigate, Tdarr node, subgen) |
| [**🔥 Agni Server Manual (retired)**](docs/AGNI-SERVER.md) | Historical manual of the retired third node; [return plan](docs/plans/2026-11-AGNI-RETURN-PLAN.md) |
| [**🔒 Zero-Trust Networking**](docs/networking.md) | Tailscale mesh, DNS, Cloudflare DNS-01 SSL, 0 open public ports |
| [**🌐 Network Speed & Backhaul Audit**](docs/2026-11-NETWORK-SPEED-AND-TOPOLOGY-AUDIT.md) | EasyMesh Gigabit Ethernet backhaul resolution & fleet throughput telemetry |
| [**🎧 Audiobook Stack Architecture**](docs/plans/2026-11-AUDIOBOOK-ECOSYSTEM-AND-REORGANIZATION-PLAN.md) | Audiobookshelf, Chaptarr (.NET 10) and Libation Headless sync |
| [**📦 Full Service Matrix**](docs/services.md) | Container catalog, port mappings and health checks |
| [**🚑 Operations Playbook**](docs/OPERATIONS-PLAYBOOK.md) | Backup verification, ZFS snapshots and disaster recovery |
| [**🤖 Agent Operating Guide**](AGENTS.md) | AI agent directives, skills portfolio, Portainer API tooling and branching lifecycle (`CLAUDE.md` imports it for Claude Code) |
| [**🔁 Agent Handoff**](docs/handoff/HANDOFF.md) | Current state, traps ("readings that lied") and the resume prompt |
| [**🤖 AI Stack (historical)**](docs/AI-STACK.md) | The removed local-LLM stack and the planned cloud-only gateway |
| [**🏗️ Redesign Blueprint (historical)**](docs/HOME-SERVER-REDESIGN.md) | The earlier 3-node design that the 2026-11 consolidation superseded |

---

## 🗺️ Fleet Topology & Node Specialization

Two physical nodes on a Gigabit LAN (~114 MB/s measured) and an encrypted Tailscale WireGuard mesh:

```
┌───────────────────────────────────────────────────────────────────────────────────────────────┐
│                                KRYNET 2-NODE CLUSTER TOPOLOGY                                 │
├───────────────────────────────────────────────┬───────────────────────────────────────────────┤
│ 🌟 PRIME (192.168.0.100)                       │ ⚡ LEGION (192.168.0.150)                      │
│ Core: ingress, DNS, vault, monitoring, storage │ Smart home, secondary DNS and GPU compute     │
├───────────────────────────────────────────────┼───────────────────────────────────────────────┤
│ • TrueNAS SCALE 25.04                          │ • Ubuntu Server 26.04 LTS                     │
│ • Caddy Reverse Proxy (wildcard TLS)           │ • Home Assistant + Matter + Alexa bridge      │
│ • AdGuard Home PRIMARY DNS (sync origin)       │ • AdGuard Home SECONDARY DNS + sync           │
│ • Vaultwarden Password Vault                   │ • NVIDIA RTX 3060 6GB (CUDA)                  │
│ • Prometheus, Grafana, Gatus, Healthchecks     │ • Immich ML remote offload                    │
│ • Gotify, Dozzle hub, Homepage, Copyparty      │ • Frigate NVR, subgen subtitles               │
│ • Portainer Server (manages both nodes)        │ • Tdarr GPU transcode node                    │
│ • ZFS pools: orion & andromeda                 │ • Tailscale, backup job, Portainer agent      │
│ • Immich, Jellyfin, *Arr, Paperless-ngx        │ • NVIDIA GPU metrics exporter                 │
│ • Gluetun VPN + autonomous VPN watchdog        │                                               │
│ • Audiobookshelf, Libation, Tdarr server       │                                               │
└───────────────────────────────────────────────┴───────────────────────────────────────────────┘
```

---

## 🖥️ Hardware Infrastructure Matrix

| Node | Form Factor | CPU | RAM | Primary Storage | Pool Storage | GPU / Accelerator |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **🌟 Prime** | Custom Tower | Intel Core i3-10100F (4C/8T @ 3.6GHz) | 32GB DDR4 (non-ECC) | 500GB SATA SSD (boot, single) | `orion` 2×2TB WD Blue (ZFS mirror) + `andromeda` 2×4TB WD Red Plus (ZFS mirror) | NVIDIA GTX 1060 3GB |
| **⚡ Legion** | Laptop Server | Intel Core i7-12700H (14C/20T) | 16GB DDR5 | 1TB NVMe | NFS share from Prime (`/data`) | NVIDIA GeForce RTX 3060 6GB GDDR6 |
| **🔥 Agni** *(RETIRED 2026-11)* | Mini PC | Intel N150 (4C/4T) | 16GB DDR5 | 512GB NVMe (DRAM-less controller; failed) | — | Intel UHD (QuickSync) |

Prime is a single point of failure for the core services (single boot SSD, non-ECC RAM, no UPS data link). That risk, and the open hardware-assurance items, are tracked in [`docs/handoff/HANDOFF.md`](docs/handoff/HANDOFF.md).

---

## 🤖 The Control Plane: Agentic AI Pair-Programming

The cluster is managed, provisioned, debugged and monitored by **agentic AI** running from a central development machine, over passwordless ED25519 SSH and the Portainer REST API.

```
                  ┌──────────────────────────────────────────────────┐
                  │          👨‍💻 Central Developer Mac Control Plane   │
                  │      (Claude Code / OpenCode / Antigravity)      │
                  └─────────┬───────────────────┬────────────────────┘
                            │                   │
               Passwordless │ SSH               │ Portainer REST API
               ED25519 Keys │                   │ (Token Authenticated)
                            ▼                   ▼
    ┌────────────────────────────────────────────────────────────────────────┐
    │                       KRYNET 2-NODE CLUSTER                            │
    │        🌟 Prime (192.168.0.100) ──────── ⚡ Legion (192.168.0.150)       │
    └────────────────────────────────────────────────────────────────────────┘
```

### 🧠 Key AI Management Highlights
1. **No manual compose copy-pasting:** agents use [`scripts/portainer-helper.sh`](scripts/portainer-helper.sh) to query environments and deploy stacks. Docker on Prime needs `sudo`, so file writes and `exec` go through the Portainer Docker API with [`scripts/prime-put-file.sh`](scripts/prime-put-file.sh) and [`scripts/prime-exec.sh`](scripts/prime-exec.sh).
2. **Skills (`.agents/skills/`)**, each validated against the live fleet:
   - 🏥 [**`fleet-health`**](.agents/skills/fleet-health/SKILL.md): automated cluster diagnostics (containers, ZFS, GPU, Tailscale, DNS parity, stacks, Gatus, backups, backhaul).
   - 🐳 [**`portainer-ops`**](.agents/skills/portainer-ops/SKILL.md): multi-node stack deployment, rollback and lifecycle.
   - 💾 [**`backup-dr`**](.agents/skills/backup-dr/SKILL.md): 3-2-1 backup verification and disaster-recovery runbooks.
   - 🔄 [**`caddy-proxy`**](.agents/skills/caddy-proxy/SKILL.md): validated, zero-downtime reverse-proxy reloads.
   - 🏠 [**`homeassistant-ops`**](.agents/skills/homeassistant-ops/SKILL.md): smart-home operations and host-move lessons.
   - 🌐 [**`krynet-fleet`**](.agents/skills/krynet-fleet/SKILL.md): fleet-wide SSH, service map and health checks.
   - 🔁 [**`session-handoff`**](.agents/skills/session-handoff/SKILL.md): keeps the handoff docs current so any agent can take over.
   - 📦 [**`personal-transfer`**](.agents/skills/personal-transfer/SKILL.md): moving work from a restricted laptop to the machine that pushes.
3. **`CLAUDE.md` + `AGENTS.md`:** `AGENTS.md` is the single source of truth for fleet rules; the root [`CLAUDE.md`](CLAUDE.md) imports it for Claude Code. Run `scripts/link-skills.sh` once so Claude Code discovers the skills.
4. **Validators:** [`scripts/fleet-validate.sh`](scripts/fleet-validate.sh) (read-only health), [`scripts/drift-check.sh`](scripts/drift-check.sh) (repo vs live), [`scripts/check-docs.py`](scripts/check-docs.py) (links, skill frontmatter, repo paths).
5. **Branch-per-task & Conventional Commits** for every change to stacks, scripts and docs, with a "readings that lied" log ([`docs/handoff/TRAPS.md`](docs/handoff/TRAPS.md)) so agents stop repeating the same misdiagnoses.
6. **No local LLM anymore:** the local Ollama/LiteLLM/OpenWebUI stack was removed in the consolidation (archived at `stacks/Archive/legion/`); a cloud-only LiteLLM gateway on Prime is the planned last phase.

---

## 🔒 Zero-Trust Networking & DNS

KryNet enforces a strict **Zero Open WAN Ports** posture: no ports are forwarded and there is no public ingress. Off-LAN access is Tailscale only.

```
                      ┌─────────────────────────────────────────┐
                      │    Zero Open Public WAN Ports (Router)  │
                      └────────────────────┬────────────────────┘
                                           │
                        ┌──────────────────┴──────────────────┐
                        │                                     │
           ┌────────────▼────────────┐           ┌────────────▼────────────┐
           │   Tailscale WireGuard   │           │    Local LAN Ingress    │
           │  Mesh VPN + subnet route│           │  (Home WiFi / Ethernet) │
           └────────────┬────────────┘           └────────────┬────────────┘
                        │                                     │
                        └──────────────────┬──────────────────┘
                                           ▼
                      ┌─────────────────────────────────────────┐
                      │   AdGuard Home (Prime primary, Legion   │
                      │   secondary): *.krynet.cc, *.kkasbi.in, │
                      │   *.lan.kkasbi.in ➔ 192.168.0.100       │
                      └────────────────────┬────────────────────┘
                                           ▼
                      ┌─────────────────────────────────────────┐
                      │  Prime Caddy Ingress (wildcard SSL TLS) │
                      └─────────────────────────────────────────┘
```

* **DNS:** the router hands out Prime (primary) and Legion (secondary). Both AdGuards rewrite the three domains to Prime's **LAN** IP (never a Tailscale IP, which LAN devices without Tailscale could not reach). Legion's AdGuard is synced from Prime every 10 minutes, and parity is a health check.
* **Tailscale split DNS:** `kkasbi.in`, `lan.kkasbi.in` and `krynet.cc` resolve through Prime's tailnet address; Prime advertises `192.168.0.0/24` as a subnet route, so remote devices use the same URLs as at home.
* **Automated Cloudflare DNS-01 SSL:** Caddy on Prime acquires and renews wildcard Let's Encrypt certificates for all three domains through outbound Cloudflare DNS API challenges, with no public HTTP ingress.

---

## 📦 Complete Categorized Service Catalog

| Category | Service | Node | Port | Ingress URL | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Ingress & DNS** | **Caddy** | Prime | 80/443 | `*.krynet.cc` | Ingress reverse proxy & wildcard TLS |
| | **AdGuard Home (Primary)** | Prime | 53/7000 | `adguard.krynet.cc` | DNS filtering & rewrites (sync origin) |
| | **AdGuard Home (Secondary)** | Legion | 53/7000 | `adguard2.krynet.cc` | Redundant DNS, synced from Prime |
| | **AdGuard Home Sync** | Legion | 8082 | `adsync.krynet.cc` | Config sync Prime → Legion |
| **Smart Home** | **Home Assistant** | Legion | 8123 | `ha.krynet.cc` | Smart-home automation hub (+ Alexa bridge on :8080) |
| | **Matter Server** | Legion | 5580 | N/A (Internal) | Matter controller for Home Assistant |
| | **Frigate** | Legion | 5000 | N/A (Internal) | NVR with GPU detectors (cameras paused) |
| **GPU & Compute** | **Immich ML Node** | Legion | 3003 | N/A (Worker) | Remote CUDA embeddings & face recognition |
| | **Tdarr Transcode Node** | Legion | N/A | N/A (Worker) | NVENC video transcoding worker (pinned to the server version) |
| | **subgen** | Legion | 9000 | `subgen.krynet.cc` | Whisper subtitle generation |
| **Media & Photos** | **Immich Server** | Prime | 2283 | `photos.krynet.cc` | Photo management |
| | **Jellyfin** | Prime | 8096 | `media.krynet.cc` | Media streaming |
| | **Jellystat** | Prime | 3005 | `jellystat.krynet.cc` | Jellyfin viewing analytics |
| | **Audiobookshelf** | Prime | 13378 | `abs.krynet.cc` | Audiobooks & podcasts |
| | **Libation Headless** | Prime | N/A (Internal) | N/A | Automated Audible library sync |
| **Automation** | **Chaptarr** | Prime | 8789 | `chaptarr.krynet.cc` | Audiobook PVR & *Arr sync |
| | **Sonarr / Radarr / Prowlarr / Bazarr** | Prime | 8989 / 7878 / 9696 / 6767 | `sonarr.` / `radarr.` / `indexer.` / `bazarr.krynet.cc` | TV, movies, indexers, subtitles |
| | **Seerr** | Prime | 5055 | `request.krynet.cc` | Media discovery & requests |
| | **Gluetun VPN** + **VPN Watchdog** | Prime | N/A | N/A (Gateway) | WireGuard kill-switch gateway with autonomous auto-healing |
| | **qBittorrent / SABnzbd** | Prime | 8080 / 8085 | `qb.` / `nzb.krynet.cc` | Download clients (through the VPN) |
| **Productivity** | **Vaultwarden** | Prime | 8222 | `vault.krynet.cc` | Bitwarden-compatible password vault (signups disabled) |
| | **Paperless-ngx** | Prime | 8089 | `docs.krynet.cc` | Document archiving & OCR |
| | **FreshRSS** | Prime | 8086 | `rss.krynet.cc` | RSS aggregator |
| | **Copyparty** | Prime | 3923 | `file.krynet.cc` | Web file server |
| **Observability** | **Prometheus** | Prime | 9090 | `prom.krynet.cc` | Metrics database (TSDB on the `andromeda` pool) |
| | **Grafana** | Prime | 3000 | `grafana.krynet.cc` | Fleet & GPU dashboards |
| | **Gatus** | Prime | 3001 | `status.krynet.cc` | Service probes & alerts |
| | **Healthchecks** | Prime | 8000 | `hc.krynet.cc` | Dead-man's switch for the 12-hour backup jobs |
| | **Gotify** | Prime | 8091 | `notify.krynet.cc` | Push notifications |
| | **Dozzle** | Prime | 8088 | `logs.krynet.cc` | Log viewer (hub + Legion agent) |
| | **NVIDIA GPU Exporter** | Legion | 9835 | N/A (Prometheus) | RTX 3060 thermals & VRAM metrics |
| | **Homepage** | Prime | 3075 | `home.krynet.cc` | Unified dashboard |
| **Platform** | **Portainer Server** | Prime | 9443 | `portainer.krynet.cc` | Single control plane: endpoint 2 = Prime, endpoint 12 = Legion |

---

## 💾 3-2-1 Backup & Disaster Recovery Architecture

```
┌───────────────────┬───────────────────────────────┬────────────────────────────────────────┐
│ Node / Target     │ Layer 1: Local Snapshots      │ Layer 2: Encrypted pCloud Cloud Backup │
├───────────────────┼───────────────────────────────┼────────────────────────────────────────┤
│ **🌟 Prime**      │ 🟢 `orion/apps-config`        │ 🟢 `pcloud:Backups/Krynet-Prime` (12h)  │
│ (`.100`)          │ • Hourly (keep 3d)            │ • `/Configs` (app configs)             │
│                   │ • Daily (keep 14d)            │ • `/Apps` (Immich DB dumps, Paperless) │
│                   │ 🟢 `andromeda/apps`           │ • Vaultwarden: atomic SQLite snapshot  │
│                   │ • Daily 02:00 (keep 14d)      │   (daily cron, 14-day prune)           │
├───────────────────┼───────────────────────────────┼────────────────────────────────────────┤
│ **⚡ Legion**      │ Home Assistant native backups │ 🟢 `pcloud:Backups/Krynet-Legion` (12h) │
│ (`.150`)          │ (daily, keep 7)               │ (HA config + backups, AdGuard, Frigate;│
│                   │                               │  the live recorder DB is excluded)     │
└───────────────────┴───────────────────────────────┴────────────────────────────────────────┘
```

Backups are monitored by Healthchecks dead-man's switches: a job that stops pinging raises an alert. **A backup is a hypothesis until it has been restored:** see the `backup-dr` skill, and note the "silent zeros" entry in [`docs/handoff/TRAPS.md`](docs/handoff/TRAPS.md) (a failing SSD returned zero-filled files without any error: always zero-check an extraction).

---

## 🚀 Quickstart: Reproducing & Deploying This Cluster

### 1. Prerequisites
* **Operating systems:** Ubuntu Server 24.04/26.04 LTS (Legion), TrueNAS SCALE (Prime).
* **Software:** Docker 26+, Docker Compose v2, NVIDIA Container Toolkit (for CUDA workloads), Tailscale, Portainer.
* **Network:** static LAN IPs (`192.168.0.x`) and a Tailscale mesh.

### 2. Provide secrets (never in git)
Stacks reference `${VAR}` names; supply the values as the **Portainer stack environment**. Templates are in `stacks/prime/.env.example` and `stacks/legion/.env.example`; `.env*` files are git-ignored.

```bash
git clone https://github.com/kushagrakasbi/KryNet-Homelab.git && cd KryNet-Homelab
cp stacks/prime/.env.example stacks/prime/.env      # fill in locally, never commit
cp stacks/legion/.env.example stacks/legion/.env
```

### 3. Deploy stacks via the Portainer API tooling
```bash
# One Portainer manages both nodes; keep the token outside the repo
mkdir -p ~/.portainer && printf '%s' "$YOUR_PRIME_PORTAINER_TOKEN" > ~/.portainer/prime_token && chmod 600 ~/.portainer/prime_token

# Core services on Prime
./scripts/portainer-helper.sh deploy prime caddy-stack stacks/prime/caddy-stack.yml stacks/prime/.env
./scripts/portainer-helper.sh deploy prime vaultwarden-stack stacks/prime/vaultwarden-stack.yml stacks/prime/.env
./scripts/portainer-helper.sh deploy prime media-stack stacks/prime/media-stack.yml stacks/prime/.env

# Smart home, secondary DNS and GPU workloads on Legion
./scripts/portainer-helper.sh deploy legion homeassistant stacks/legion/homeassistant.yml
./scripts/portainer-helper.sh deploy legion adguard-stack stacks/legion/adguard-stack.yml stacks/legion/.env

# Verify
scripts/fleet-validate.sh      # read-only health check (exit 0 = healthy)
scripts/drift-check.sh         # repo vs live stack/config drift (exit 0 = none)
```

---

## 📁 Repository Directory Structure

```
.
├── .agents/skills/             # Agentic AI skills (8): fleet-health, portainer-ops, backup-dr, caddy-proxy,
│                               #   homeassistant-ops, krynet-fleet, session-handoff, personal-transfer
├── config/                     # Configuration sources of truth
│   ├── caddy/                  # Caddyfile reverse proxy rules & wildcard routing
│   ├── gatus/                  # Service health probe definitions & alerts
│   ├── prometheus/             # Scrape configuration and fleet alert rules
│   ├── grafana/                # Auto-provisioned datasources & dashboard JSONs
│   ├── homepage/               # Unified dashboard configuration
│   ├── adguard-sync/           # AdGuard sync (credentials come from env)
│   ├── litellm/                # Gateway rules for the planned cloud-only LiteLLM
│   └── vpn-watchdog/           # Gluetun health checking & auto-healing script
├── docs/                       # Documentation suite
│   ├── PRIME-SERVER.md  LEGION-SERVER.md  AGNI-SERVER.md (retired)
│   ├── networking.md  services.md  OPERATIONS-PLAYBOOK.md  NETWORKING-QUICKREF.md
│   ├── 2026-11-NETWORK-SPEED-AND-TOPOLOGY-AUDIT.md
│   ├── handoff/                # Agent state, handoff, traps and progress log
│   └── plans/                  # Roadmaps, the audiobook plan and the Agni return plan
├── scripts/                    # Agent API tooling & validators
│   ├── fleet-validate.sh  drift-check.sh  check-docs.py     # health, drift, docs/skills validators
│   ├── portainer-helper.sh  prime-exec.sh  prime-put-file.sh # Portainer API deploy / exec / file-put
│   ├── ha-helper.sh  ha-baseline.sh  ha-ws.py  tuya-discover.py
│   └── tailscale-helper.sh  cloudflare-helper.sh  link-skills.sh  audiobook-validate.py
├── stacks/                     # Declarative Docker Compose stacks
│   ├── prime/                  # Core, storage, media, monitoring (Portainer endpoint 2)
│   ├── legion/                 # Home Assistant, AdGuard secondary, GPU workloads (endpoint 12)
│   └── Archive/                # Retired stacks, incl. agni-2026-11-28/ and the old local AI stack
├── AGENTS.md                   # AI agent operating directives & cluster safety rules
├── CLAUDE.md                   # Claude Code entry point (imports AGENTS.md)
└── opencode.json               # OpenCode CLI configuration
```

---

## 📄 License & Attribution

This project is licensed under the **MIT License**. Created and maintained by [Kushagra Kasbi](https://github.com/kushagrakasbi).
