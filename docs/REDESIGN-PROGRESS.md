# 📊 KryNet 3-Node Redesign — Execution Progress & Fleet Status

> ⚠️ **Historical — the August 2026 redesign.** Its status claims are not current. Live state, plan and progress: [`docs/handoff/`](handoff/HANDOFF.md).

**Status:** 🟢 **100% COMPLETE & PRODUCTION LIVE**  
**Active Branch:** `main` (All Redesign PRs Merged)  
**Nodes:** 🔥 Agni (`192.168.0.200`) | 🌟 Prime (`192.168.0.100`) | ⚡ Legion (`192.168.0.150`)  
**Last Updated:** August 23, 2026 (14:30 IST)

---

## 🗺️ Fleet Overview & Live State

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                                FLEET HEALTH SNAPSHOT                             │
├──────────────────────────┬──────────────────────────┬────────────────────────────┤
│  🔥 AGNI (192.168.0.200) │  🌟 PRIME (192.168.0.100)│  ⚡ LEGION (192.168.0.150) │
│  • OS: Ubuntu 24.04 LTS  │  • OS: TrueNAS SCALE     │  • OS: Ubuntu 26.04 LTS    │
│  • Role: Ingress & Auth  │  • Role: Storage Vault   │  • Role: AI & GPU Compute  │
│  • Ingress: Caddy Live   │  • ZFS: 6TB Mirrored     │  • GPU: RTX 3060 6GB CUDA  │
│  • Portainer Master: Live│  • Immich Server: Live   │  • Ollama: Qwen/DeepSeek   │
│  • Prometheus: 3-Node    │  • Old AI Stack: Stopped │  • Ingress: ow.lan.kkasbi.in   │
│  • Gatus: status.krynet  │  • 4GB+ RAM Reclaimed!   │  • Tdarr Worker: Live      │
└──────────────────────────┴──────────────────────────┴────────────────────────────┘
```

---

## ✅ Completed & Verified Milestones

### 1. Legion OS Installation & Hardware Hardening
- [x] **Ubuntu Server 26.04 LTS (Headless, 64-bit)** cleanly installed on Legion's 1TB NVMe.
- [x] **NVIDIA Drivers & CUDA Runtime:** Installed `nvidia-driver-595-server-open` + `nvidia-utils-595-server` (Driver 595.71.05, CUDA 13.2).
- [x] **Battery Conservation Mode:** Capped battery charging at ~60% via `battery-conservation.service` (systemd unit enabled on boot) to prevent battery swelling.
- [x] **Lid-Closed Operation:** Configured `/etc/systemd/logind.conf` with `HandleLidSwitch=ignore` and `HandleLidSwitchExternalPower=ignore`.
- [x] **Docker & NVIDIA Container Toolkit:** Docker installed, NVIDIA runtime configured (`nvidia-ctk runtime configure`), and verified working.

### 2. Fleet Git Synchronization & Universal Agent Baseline
- [x] Cloned and synchronized `home-server` repo across all nodes (`/home/legion/home-server`, `/home/agni/home-server`, `/mnt/orion/apps-config/home-server`).
- [x] Root **[`AGENTS.md`](../AGENTS.md)** established as universal operating instructions for all terminal agents across the fleet.
- [x] **[`opencode.json`](../opencode.json)** configured for autonomous agent execution.

### 3. Portainer Management & Central Ingress
- [x] **Portainer Agent** deployed on Legion (`stacks/legion/monitoring-sensors.yml`) on port `9001`.
- [x] Connected Legion environment into Agni's central Portainer Server (`https://portainer.lan.kkasbi.in`).
- [x] **Caddy Ingress Updated:** Agni's `/etc/caddy/Caddyfile` updated and reloaded with reverse proxy routes for `ow.lan.kkasbi.in`, `litellm.lan.kkasbi.in`, `ollama.lan.kkasbi.in`, and `logs3.lan.kkasbi.in`.

### 4. AI Supercomputing Stack on Legion
- [x] **AI Stack Deployed:** `stacks/legion/ai-stack.yml` active with Ollama on GPU, LiteLLM Gateway, and OpenWebUI.
- [x] **GPU Models Pulled into RTX 3060 VRAM:**
  - `qwen2.5-coder:7b` (Primary coding and sysadmin model for OpenCode).
  - `deepseek-r1:7b` (Deep reasoning and troubleshooting model).
  - `nomic-embed-text` (Fast document and knowledge search embedding model).
- [x] **Web Interface Active:** `https://ow.lan.kkasbi.in` tested and generating responses.

### 5. Immich Machine Learning Offload & Prime Resource Reclaim
- [x] **Immich ML Node Deployed:** `stacks/legion/immich-ml.yml` active on Legion port `3003` with CUDA acceleration.
- [x] **Prime Reconfiguration:** `stack.env` on Prime updated with `IMMICH_MACHINE_LEARNING_URL=http://192.168.0.150:3003`.
- [x] **Resource Reclaim:** Stopped local `immich-machine-learning` and the old `ai-stack` on Prime, saving ~4GB+ RAM and freeing up Prime's CPU.

### 6. Multi-Node Prometheus & Gatus Observability
- [x] `/home/agni/apps/docker/prometheus/config/prometheus.yml` updated with scrape targets for `agni`, `prime`, and `legion`.
- [x] `/home/agni/apps/docker/gatus/config/config.yaml` updated with 3-node core health, AI stack endpoints, and Dozzle log monitors.

### 7. Distributed Tdarr GPU Video Transcoding
- [x] NFS share created on Prime for `/mnt/orion/data`.
- [x] Mounted on Legion at `/mnt/prime-media` with fstab persistent entry.
- [x] `stacks/legion/tdarr-node.yml` deployed on Legion with RTX 3060 NVENC GPU passthrough.
- [x] Transcode pipeline configured: Migz image removal → Audio cleaning → Stream reordering → NVENC HEVC transcoding → Size check.

### 8. Cross-Fleet OpenCode CLI Agent Configuration
- [x] OpenCode CLI installed and configured on Legion, Agni, and Prime.
- [x] Configured via **[`opencode.json`](../opencode.json)** pointing to LiteLLM Gateway (`http://192.168.0.150:4000/v1`) using `qwen2.5-coder` on RTX 3060.
- [x] Added **`.agents/skills/`** (`fleet-health` and `caddy-proxy`).

### 9. Homepage Dashboard 3-Node Alignment
- [x] Updated `config/homepage/services.yaml` with clean, matching groups.
- [x] Added **Dozzle (Legion)** under Network Tools (`https://logs3.lan.kkasbi.in`).
- [x] Updated **Smart Home & AI** group with Legion OpenWebUI, LiteLLM, and Ollama.

### 10. Complete Documentation & PR Merges
- [x] Dedicated Server Manuals: [`AGNI-SERVER.md`](AGNI-SERVER.md), [`PRIME-SERVER.md`](PRIME-SERVER.md), [`LEGION-SERVER.md`](LEGION-SERVER.md).
- [x] Master Blueprint & Progress Tracker: [`HOME-SERVER-REDESIGN.md`](HOME-SERVER-REDESIGN.md), [`REDESIGN-PROGRESS.md`](REDESIGN-PROGRESS.md).
- [x] All Pull Requests reviewed, approved, and merged into `main`.

### 11. Immich v2 to v3 VectorChord Database Migration
- [x] Pre-flight redundant backups: Application SQL dump (`704MB`), TrueNAS ZFS atomic snapshots (`andromeda/apps/immich/db`, `uploads`, `ml`, `orion/apps-config`), and Portainer stack backups.
- [x] Migrated PostgreSQL vector engine from `pgvecto.rs` to **VectorChord** (`ghcr.io/immich-app/postgres:14-vectorchord0.4.3-pgvectors0.2.0`).
- [x] Upgraded `immich_server` to **v3.1.0** and Redis to **ValKey 8**.
- [x] Rebuilt VectorChord vector indexes: 87,706 CLIP vectors and 173,656 Face vectors successfully indexed on Prime.
- [x] Verified remote CUDA ML acceleration on Legion (`http://192.168.0.150:3003`).
- [x] Documented in [**`docs/upgrades/2026-08-IMMICH-V3-UPGRADE.md`**](upgrades/2026-08-IMMICH-V3-UPGRADE.md).

### 12. Zero-Trust Private Mesh & Tailscale Split DNS Transformation
- [x] Remediated Legion Tailscale node (`100.117.26.106`) into permanent Portainer stack [`stacks/legion/tailscale.yml`](../stacks/legion/tailscale.yml).
- [x] Decommissioned public Cloudflared tunnel (`cloudflared-stack-cloudflared-1`) on Agni to achieve **0 open public ports** and eliminate public attack surface.
- [x] Configured Tailscale MagicDNS Split DNS nameserver (`100.89.216.106`) to bypass mobile carrier CGNAT filtering for seamless remote access.
- [x] Retained outbound Cloudflare DNS-01 API challenges in Caddy for automated wildcard SSL (`*.krynet.cc`).
- [x] Documented in [**`docs/plans/2026-08-NETWORKING-ARCHITECTURE-PLAN.md`**](plans/2026-08-NETWORKING-ARCHITECTURE-PLAN.md).

### 13. Portainer REST API Automation & Fleet Tooling
- [x] Built [`scripts/portainer-helper.sh`](../scripts/portainer-helper.sh) for programmatic stack management across Agni, Prime, and Legion.
- [x] Integrated permanent Portainer Access Tokens (`~/.portainer/agni_token` & `~/.portainer/prime_token`).
- [x] Created [`.agents/skills/portainer-ops/SKILL.md`](../.agents/skills/portainer-ops/SKILL.md) equipping AI agents with automated stack deploy and inspection capabilities.

### 14. 3-2-1 Backups & Disaster Recovery Hardening
- [x] Fixed Prime Rclone exclusion rule to prevent 32 GB Tdarr transcode cache files from uploading to pCloud.
- [x] Enabled TrueNAS automated recursive ZFS snapshots on `andromeda/apps` (Daily 02:00, keep 14d) and `andromeda/media` (Weekly Sun 03:00, keep 30d).
- [x] Deployed automated 12-hour off-site cloud backup stack on Legion ([`stacks/legion/rclone-stack.yml`](../stacks/legion/rclone-stack.yml)) to `pcloud:Backups/Krynet-Legion`.
- [x] Documented complete database and snapshot disaster recovery runbooks in [**`docs/OPERATIONS-PLAYBOOK.md`**](OPERATIONS-PLAYBOOK.md) and [`.agents/skills/backup-dr/SKILL.md`](../.agents/skills/backup-dr/SKILL.md).

### 15. Observability, Grafana Provisioning & Discord Alerting
- [x] Deployed `nvidia-gpu-exporter` on Legion (`stacks/legion/monitoring-sensors.yml`) exposing RTX 3060 metrics on `:9835`.
- [x] Updated Prometheus master on Agni to scrape all 3 nodes + GPU exporter with 100% UP health.
- [x] Automated Grafana provisioning with pre-built production dashboards (`KryNet 3-Node Fleet Overview` and `Legion RTX 3060 GPU Metrics`).
- [x] Connected Gatus health checks to Discord webhook (`#fleet-alerts`) for instant multi-platform push notifications.

### 16. Media Pipeline Hardening & Jellystat Deployment
- [x] Verified Gluetun WireGuard VPN gateway (`138.199.60.173` Singapore) and kill-switch isolation for qBittorrent and Jellyseerr.
- [x] Verified Legion RTX 3060 Tdarr Transcode Node (`tdarr-node-legion`) hardware acceleration (`h264_nvenc`, `hevc_nvenc`, `libsvtav1`).
- [x] Deployed **Jellystat** analytics stack on Prime ([`stacks/prime/jellystat.yml`](../stacks/prime/jellystat.yml)) on port `3005`.
- [x] Configured Caddy ingress (`https://jellystat.lan.kkasbi.in`) and integrated Jellystat card into Homepage (`https://home.lan.kkasbi.in`).

### 17. Smart Home Ecosystem, Frigate AI NVR & Local Voice Infrastructure
- [x] **Home Assistant 2026 Core Modernization:** Migrated deprecated HTTP and PowerCalc sensor blocks to official schema; configured `emulated_hue` for subscription-free, instant local voice control across all Amazon Echo devices.
- [x] **Frigate AI NVR on Legion (`stacks/legion/frigate.yml`):** Deployed with NVIDIA GPU hardware accelerated decoding on Legion RTX 3060; internal `go2rtc` restreaming balancing RTSP connections to respect Tapo C200 2-connection hardware limit.
- [x] **Prime Andromeda Storage Vault Protection:** Configured 150GB ZFS quota (`andromeda/media/cctv`) with rolling 2-day continuous and 7-day event retention to permanently protect Immich photo storage.
- [x] **Multi-View KryNet Hub Dashboard (`/krynet-hub`):** Touch-optimized 6-view Lovelace UI featuring enlarged 16:9 widescreen WebRTC live camera streams, real-time power gauges, and individual socket toggles.
- [x] **Disaster Recovery & 1-Command Restore Engine:** Upgraded `./scripts/ha-helper.sh backup` with verified 450MB portable snapshot and authored `docs/HOME-ASSISTANT-DISASTER-RECOVERY-AND-MIGRATION-RUNBOOK.md`.
- [x] **Physical Wall Switch & Power-Cycle Resilience:** Hardened all automations with `continue_on_error: true`, offline state guards, and template sensor float defaults in `docs/HOME-ASSISTANT-DEVICE-RESILIENCE-GUIDE.md`.

### 18. Media Pipeline Automation, Subgen AI, Seerr v3 & Dashboard Redesign
- [x] **Recyclarr TRaSH Guides Sync:** Added `recyclarr` automated declarative quality profile, custom formats (Dolby Vision, Atmos, TrueHD), and release group scoring sync for Sonarr and Radarr.
- [x] **Subgen Whisper AI CUDA (`stacks/legion/subgen.yml`):** Dedicated speech-to-text subtitle transcription worker running on Legion RTX 3060 (`:9000`).
- [x] **Bazarr Subcleaner Integration:** Automated Python scrubbing of ads, watermarks, and HI commentary from downloaded subtitles.
- [x] **Seerr Major Upgrade (v3.4.1):** Upgraded legacy Jellyseerr to official Seerr v3.4.1 (`request.krynet.cc` / `seerr.krynet.cc`), executed database schema migration, and configured Sonarr WEB-1080p profiles.
- [x] **Jellyfin Instant Webhook Sync:** Direct library scan webhooks configured from Sonarr/Radarr directly to Jellyfin API (`media.lan.kkasbi.in`).
- [x] **Homepage Modernization & Homarr Retirement:** Restructured Homepage (`home.krynet.cc`) with Media-First layout, live weather telemetry, LED status dots, anonymized Studio Hub (Whisparr), and retired Homarr.
- [x] **Pillar 5 Strategic Architecture Blueprint Authored:** Created **`docs/plans/2026-08-CLUSTER-OBSERVABILITY-NETWORKING-AND-AI-PLAN.md`** covering Caddy dual-domain ingress/ZIA bypass, AI prompt/function calling remediation, unified Dozzle logging, and ZFS zero-copy hardlink dataset consolidation.

### 19. Unified Multi-Host Dozzle Cluster & Caddy Ingress Hardening
- [x] **Dozzle Multi-Host Cluster Architecture:** Replaced three isolated Dozzle instances with a unified master aggregator hub on Agni (`stacks/agni/monitoring-stack.yml`) connecting via TCP to lightweight Dozzle remote agents on Prime (`stacks/prime/monitoring-sensor.yml`: `7007`) and Legion (`stacks/legion/monitoring-sensors.yml`: `7007`).
- [x] **Single Ingress & Multi-Node UI:** Live at [`https://logs.lan.kkasbi.in`](https://logs.lan.kkasbi.in) with real-time multi-node switching across 🔥 Agni, 🌟 Prime, and ⚡ Legion.
- [x] **Caddy Header Hardening:** Implemented DRY `(cors_security_headers)` snippet across wildcard domain and consolidated ingress routes (decommissioned `logs2` and `logs3`).
- [x] **Observability Alignment:** Homepage and Gatus synthetic probes updated to monitor Dozzle Master Hub and remote agents with 100% GREEN health.

### 20. TrueNAS ZFS Dataset Consolidation & Zero-Copy Atomic Hardlinks
- [x] **Zero-Loss Staged Migration:** Safely migrated 1.17 TB (4,998 files) from `orion/data` to a temporary intermediate staging dataset on the `andromeda` pool (`andromeda/migration_staging`), preventing pool exhaustion (`ENOSPC`).
- [x] **Child Dataset Flattening:** Safely destroyed all 13 restrictive ZFS child datasets (`orion/data/media/*`, `orion/data/torrents/*`, `orion/data/usenet/*`) via TrueNAS middleware `midclt call pool.dataset.delete`.
- [x] **Single Unified Dataset Topology:** `/mnt/orion/data` is now a clean, single parent ZFS dataset with 100% standard TRaSH folder hierarchy.
- [x] **Data Integrity Verification:** Restored 100% of data (4,998 files verified out of 4,998 source files) with zero errors or corruption.
- [x] **POSIX & ACL Hardening:** Recursively enforced `PUID=568`, `PGID=568` (`apps:apps`), `chmod 777`, and stripped inherited ACLs via TrueNAS middleware `midclt call filesystem.setperm`.
- [x] **Atomic Zero-Copy Hardlink Verified:** Tested `ln /mnt/orion/data/torrents/complete/test_hardlink.mkv /mnt/orion/data/media/movies/test_hardlink.mkv` — confirmed identical inode `5321`, hardlink count `2`, and instant 0ms linking without cross-device `EXDEV` boundaries.
- [x] **Staging Decommission & Space Reclaim:** Deleted temporary staging dataset on `andromeda`, fully reclaiming 1.4 TB of free space on the Andromeda mirror pool.
- [x] **Fleet Media Stacks Live:** Restarted `media-stack` on Prime and `tdarr-node` on Legion via Portainer REST API (`./scripts/portainer-helper.sh`) with all containers healthy and operational.


---

## 📋 Critical Path Summary Table

| Service | Node | Port | Public URL / Access | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Caddy Ingress** | Agni | 80/443 | `*.krynet.cc`, `*.lan.kkasbi.in` | 🟢 Operational |
| **Home Assistant Core** | Agni | 8123 | `ha.lan.kkasbi.in` | 🟢 Operational |
| **Matter Server** | Agni | 5580 | Internal (`ws://127.0.0.1:5580`)| 🟢 Operational |
| **Frigate AI NVR** | Legion | 5000 | `nvr.lan.kkasbi.in` | 🟢 Operational |
| **Subgen Whisper AI** | Legion | 9000 | `subgen.lan.kkasbi.in` | 🟢 Operational |
| **AdGuard Primary** | Agni | 53/7000 | `adguard2.lan.kkasbi.in` | 🟢 Operational |
| **Portainer Server** | Agni | 9443 | `portainer.lan.kkasbi.in` | 🟢 Operational |
| **Prometheus Master**| Agni | 9090 | `prom.lan.kkasbi.in` | 🟢 Operational |
| **Gatus Status** | Agni | 3001 | `status.lan.kkasbi.in` | 🟢 Operational |
| **Homepage** | Agni | 3075 | `home.lan.kkasbi.in` | 🟢 Operational |
| **Dozzle Unified Hub** | Agni | 8088 | `logs.lan.kkasbi.in` | 🟢 Operational (3-Node) |
| **Immich Core** | Prime | 2283 | `photos.lan.kkasbi.in` | 🟢 Operational |
| **Jellyfin** | Prime | 8096 | `media.lan.kkasbi.in` | 🟢 Operational |
| **Seerr (v3.4.1)** | Prime | 5055 | `request.lan.kkasbi.in` | 🟢 Operational |
| **Sonarr / Radarr / Bazarr** | Prime | 8989/7878/6767 | `sonarr.lan.kkasbi.in`, etc. | 🟢 Operational |
| **Recyclarr** | Prime | - | Internal TRaSH Sync | 🟢 Operational |
| **ZFS Pools** | Prime | - | `/mnt/orion`, `/mnt/andromeda` | 🟢 Healthy |
| **OpenWebUI** | Legion | 3999 | `ow.lan.kkasbi.in` | 🟢 Operational |
| **LiteLLM Gateway** | Legion | 4000 | `litellm.lan.kkasbi.in` | 🟢 Operational |
| **Ollama (CUDA)** | Legion | 11434 | `ollama.lan.kkasbi.in` | 🟢 Operational |
| **Immich ML (CUDA)**| Legion | 3003 | Internal API (`:3003`) | 🟢 Operational |
| **Tdarr Node** | Legion | - | Node in `tdarr.lan.kkasbi.in` | 🟢 Operational |
| **Portainer Agent** | Legion | 9001 | Internal (`192.168.0.150:9001`)| 🟢 Operational |

