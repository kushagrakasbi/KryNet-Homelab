# 🚀 KryNet Fleet Upgrades & Enhancements History

This directory documents all major version upgrades, database engine migrations, and system enhancements executed across the KryNet 3-node homelab fleet (**🔥 Agni**, **🌟 Prime**, **⚡ Legion**).

---

## 📜 Upgrade History & Changelogs

| Date | Target Node(s) | Upgrade / Migration | Key Changes | Document |
| :--- | :--- | :--- | :--- | :--- |
| **2026-10-25** | 🔥 Agni, ⚡ Legion, 🌟 Prime | **Fleet Upgrade — Phase 4: High-Impact Core Platforms** | Home Assistant `2026.10.4` & Matter Server (1.6GB pre-flight tarball), Frigate NVR `0.18.2` TensorRT/CUDA (DB migrations 033-035 + config auto-migration), Jellyfin `latest` (ZFS snapshot), Portainer CE & Agents `2.45.3` fleet-wide lockstep upgrade | **2026-10-FLEET-UPGRADE-PHASE-4.md** |
| **2026-10-25** | ⚡ Legion, 🌟 Prime, 🔥 Agni | **Fleet Upgrade — Phase 3: AI Compute & Productivity Core** | Ollama `0.40.11` (CUDA RTX 3060 tested), OpenWebUI `0.12.4`, LiteLLM AI gateway, Paperless-NGX (Postgres backup + ZFS atomic snapshots), Vaultwarden `1.37.4` password vault, Copyparty file server, aligned Legion explicit GPU device nodes | **2026-10-FLEET-UPGRADE-PHASE-3.md** |
| **2026-10-25** | 🌟 Prime, ⚡ Legion, 🔥 Agni | **Fleet Upgrade — Phase 2: Media Pipeline & Automation Stack** | ARR suite upgrades (Radarr 6.4.4, Sonarr 4.0.20, Prowlarr 2.6.5, Bazarr 1.6.2, Whisparr 2.2.0, SABnzbd 5.1.3, Seerr 3.5.1, Flaresolverr 3.5.1), Tdarr v3 dev distributed cluster with Legion RTX 3060 NVENC GPU worker, FreshRSS 1.30.4, Audiobookshelf 2.37.2, Jellystat analytics, Jellyfin pinned to 10.11.11, Nucleus added to Homepage dashboard | **2026-10-FLEET-UPGRADE-PHASE-2.md** |
| **2026-10-25** | 🔥 Agni, 🌟 Prime, ⚡ Legion | **Fleet Upgrade — Phase 1: Observability, Dashboards & Remote Mesh** | Lockstep Dozzle cluster upgrade (`v10.7.4` ➔ `v11.3.5`), Prometheus `3.15.1`, Grafana `13.2.4`, Gatus `5.37.0`, Gotify `3.1.1`, Homepage `v2.7.0`, Speedtest-Tracker `v1.15.1`, Tailscale `1.104.2` fleet-wide, aligned Legion GPU device node mounts | **2026-10-FLEET-UPGRADE-PHASE-1.md** |
| **2026-10-25** | 🌟 Prime, ⚡ Legion | **Immich v3.1.0 ➔ v3.3.5 Upgrade** | Patched eMudhra CA compromise & Node.js CVEs, executed 13 additive DB migrations with zero schema drift, enabled TensorRT RTX ML acceleration (`MACHINE_LEARNING_MODEL_REVISION=v2`) on Legion RTX 3060 | **2026-10-IMMICH-V3-3-5-UPGRADE.md** |
| **2026-08-26** | 🔥 Agni, 🌟 Prime, ⚡ Legion | **Fleet Audit, Hardening & Telemetry Upgrade** | Hardened `.gitignore`, purged ghost stacks, upgraded Portainer agents to 2.40.0, expanded Legion NVMe to 936GB, standardized healthchecks across 31 stacks, resolved HA proxy & Tdarr distributed NFS transcode cache, provisioned Grafana alerting to Gotify & Discord | **2026-08-FLEET-AUDIT-HARDENING-AND-METRICS.md** |
| **2026-08-23** | 🌟 Prime, ⚡ Legion | **Immich v2 ➔ v3 Upgrade** | Shift from `pgvecto.rs` to **VectorChord** (`vchord.so` + `pgvector`), 87k CLIP + 173k Face vectors reindexed, ValKey 8, Power Tools `latest`, Legion CUDA ML offload | [**2026-08-IMMICH-V3-UPGRADE.md**](2026-08-IMMICH-V3-UPGRADE.md) |
| **2026-08-23** | 🔥 Agni, 🌟 Prime, ⚡ Legion | **3-Node Redesign & Hardware Realignment** | Decommissioned old NUC, provisioned Legion (Ubuntu Server 26.04 Headless + RTX 3060 CUDA), migrated Ingress to Agni Caddy, centralized observability | [**../HOME-SERVER-REDESIGN.md**](../HOME-SERVER-REDESIGN.md) |

---

## 🛡️ Production Upgrade Standard Operating Procedures (SOP)

For all future service and database upgrades:
1. **Application-Level Backup:** Always generate a compressed dump (`pg_dump`, export script, etc.) before making stack changes.
2. **Storage-Level Atomic Snapshot:** Take TrueNAS ZFS atomic dataset snapshots (`midclt call zfs.snapshot.create ...`) on affected datasets.
3. **Stack Configuration Backup:** Back up existing `docker-compose.yml` and `stack.env` before modifying Portainer stacks.
4. **Zero-Downtime / Low-Downtime Execution:** Manage lifecycle strictly via **Portainer Stacks** and verify health using multi-node observability tools (Gatus, Prometheus, cAdvisor).
