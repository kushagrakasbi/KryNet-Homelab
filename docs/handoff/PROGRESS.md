# 📈 Progress log — newest first

Each entry: what changed, **how it was verified**, and anything a later agent must not re-derive.
Add an entry at every milestone, not at the end of the session (`session-handoff` skill).
Older detail (Aug–Sep 2026) lives in the owner's planning notes; this log starts where the repo became
the source of truth for handoff.

---

## 2026-12-02 (late) — Frigate removed, go2rtc on loopback, five-tab dashboards

- **Frigate stopped at 23:22:27 IST on 2026-12-02** (owner yes; PR #96 has the runbook and the verification). It had been only a go2rtc restream since its cameras were disabled on 2026-10-02, and it published that restream (`:8554`) and its API (`:5000`) to the whole LAN. **go2rtc is Portainer stack 90 on Legion, loopback only** (`127.0.0.1:8554`, `:1984`, no webrtc module); camera credentials are stack env. Frigate's data directory is **kept until the owner says to delete it**; stack 87 is removed.
- HA: the 3 generic cameras use the loopback restream and 3 new `camera.*_camera_sub` entities stream the substreams. Verified: `camera_proxy` 200 and a WebRTC answer for all 6, 0 Frigate entities, nothing listening on `192.168.0.150:8554/8555/5000/1984`, Gatus 45/45, `fleet-validate` HEALTHY.
- **tplink cameras recovered** after the owner restarted them (Bedroom and Kids entries reloaded); all three privacy switches are available again and **`alert_camera_down_6h` is back on**.
- **KryNet dashboards are five tabs** (hub and mobile): Home, Rooms & Lights, Cameras, Energy, System; camera views are subviews. Protected mains and the rack and Legion strips stay `more-info` readouts; no entity or automation changed.
- **P11 baseline window is now Nov 30 00:00 → Dec 2 23:22 IST**, because stopping Frigate was P11.3.
- **Owner items** (details in HANDOFF §4): enter the latest bill (`bill_units`, `bill_amount`, `bill_period_end`); Entrance Light `.130` and Water Purifier `.134` are off the LAN; the PS5 meter-stale false positive; Rack socket 4 (Agni) can be switched off once Agni is confirmed unplugged.

---

## 2026-12-02 — Gatus post-soak checks live, Homepage revamp, sde evidence

- **Gatus #91 applied** (owner yes): config put as `568:568`, only the `gatus` container restarted. **46/46 passing** after two probe cycles, including the
  Prometheus-based `Legion GPU (Driver)` check; `drift-check` 0, `fleet-validate` HEALTHY.
- **Homepage revamp** (PR #95, applied live, owner yes): two tabs (Home, Admin), `siteMonitor` instead of `ping` (ICMP of the host only), dead cards removed
  (OpenWebUI and LiteLLM until P12, Recyclarr, FlareSolverr), KryDash card, Prometheus widget, `dash.*` dropped from `HOMEPAGE_ALLOWED_HOSTS`.
  Image pinned to **`v2.9.1`** (was `:latest` = v1.8.0, which predates the Jellyfin 10.12 auth fix, so the Jellyfin card was empty).
  **Rollback:** image `homepage:pre-2026-12-02` (also `v1.8.0-pre-v2`) and the config copy `/mnt/orion/apps-config/homepage.bak-20261202T222747` on Prime.
  Verified: 30/30 widget proxy calls 200, 35 siteMonitor checks 200, live files identical to the repo. Homepage takes 1-2 minutes to start after a redeploy (502 meanwhile).
- **sde (WDC WD20EZBX on `ata5`) is still on a bad link.** Kernel ring buffer (23 h): **1004 "SATA link up" lines, all at 1.5 Gbps**, `UDMA/33`,
  about one re-link a minute. `Power_Cycle_Count` **20682** (17279 on Nov 29 morning, 17401 at 15:06 that day); Reallocated, Pending and UDMA_CRC are 0.
  Pools `orion` and `andromeda` ONLINE, 0 errors; both scrubs ran clean on Nov 30. No root-free route to the full kernel log: the evidence came from a short-lived privileged container.
- **Owner fixes the cable this weekend.** If link5 is not back at 6.0 Gbps by Sun Dec 6, that Sunday's 23:00 scrubs are **skipped** (owner yes, Dec 2). The reviewer runs the check at 21:33 that day.
  Scrub thresholds are **still 5** for both tasks (set back to 35 only after clean scrubs on a good link).
- **Backhaul re-test:** 114.4, 114.2, 114.7 MB/s a minute apart. The 47.5 MB/s reading in `fleet-validate` was a one-off dip.

---

## 2026-11-28 — Consolidation 3 → 2 nodes: Agni retired from service (Prime core, Legion Home Assistant)

Full step-by-step log with evidence: `the maintainer's private planning notes`. Summary of what changed and how it was verified:

- **Why:** Agni's root SSD went read-only on 2026-11-23 (dying; `containerd` dead). Everything on it was moved.
- **DNS/ingress (P1):** router primary → Prime; Prime AdGuard rewrites → `192.168.0.100`; Cloudflare `*.kkasbi.in`/`*.lan.kkasbi.in` → `.100`,
  `*.krynet.cc` → `100.102.169.42`; Tailscale split DNS → `100.102.169.42`. Verified with `dig` on three resolvers and 16 URLs (200/302).
- **Extraction (P3):** one `sudo tar` of Agni's app data → Legion → pCloud, sha256-matched; HA recorder DB `integrity_check` ok (last state 2026-11-23).
- **Legion (P4/P5/P7/P6):** kernel hold + NVIDIA udev rule installed; all 9 Legion stacks adopted into Prime's Portainer (endpoint 12; ids 80–88);
  Ollama/LiteLLM/OpenWebUI removed; AdGuard secondary + sync live with credentials out of git; **Home Assistant + Matter moved to Legion**
  (542 entities, 0 new unavailable, automations/protected loads identical to the pre-move baseline, drift-check 0).
- **Prime (P2):** services verified; Prime backup excludes fixed; Vaultwarden daily atomic snapshot via TrueNAS cron.
- **Found on the way (see `TRAPS.md`):** GPU lost after `daemon-reload`; Tdarr node/server version skew after a restart; AdGuard `stats.db` from a
  dying disk crash-loops; Tuya devices need a broadcast before the new host can ARP them; a rejected tool call can still execute.
- **Not yet done:** owner Alexa/phone checks, P8 (power off Agni, repo sweep, PR), P9 hardware assurance, P10–P12.

---

## 2026-11-22 — Agni Maxio MAP1202 APST freeze root cause, permanent kernel GRUB fix & post-reboot fleet validation

- 🔬 **Agni Lockup Root-Cause Diagnosis (Hardware Defect Ruled Out):**
  - Ruled out physical hardware component failure (0 MCE kernel exceptions, 0 EDAC memory bus parity errors, normal CPU thermals ~54 °C, clean NVMe SMART health).
  - Pinpointed the root cause: Agni's root NVMe drive is a YC ELECTRONIX 512GB SSD powered by the **MAXIO MAP1202 DRAM-less controller** (`1e4b:1202`, firmware `SN13354`). Under idle Linux workloads, this controller's Autonomous Power State Transitions (APST PS3/PS4) fail to wake on incoming I/O requests, causing all root filesystem I/O to wedge indefinitely in uninterruptible `D` state while network hardware softirqs continue answering ICMP pings. Concurrently, Intel Alder Lake-N (N150) package C-states (`C8/C10`) deadlock when the PCI bus stalls.
- 🛡️ **Permanent Kernel & Hardware Resilience Fix:**
  - Configured permanent GRUB drop-in `/etc/default/grub.d/99-fleet-resilience.cfg`:
    `GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT intel_idle.max_cstate=1 pcie_aspm=off nvme_core.default_ps_max_latency_us=0"`
  - Updated GRUB (`update-grub`), rebooted Agni, and verified active command line via `/proc/cmdline`.
  - Disables NVMe APST deep sleep (`nvme_core.default_ps_max_latency_us=0`), disables PCIe link ASPM power reduction (`pcie_aspm=off`), and caps idle states to C1 (`intel_idle.max_cstate=1`).
- 🐶 **Watchdog Persistence (Ubuntu 24.04 HWE Denylist Override):**
  - Identified that Ubuntu 24.04 HWE kernel packages deny-list watchdog drivers (`softdog`, `iTCO_wdt`) in `/usr/lib/modprobe.d/blacklist_linux-hwe-7.0_*.conf`, preventing `systemd-modules-load` from auto-inserting them at boot.
  - Staged `/etc/systemd/system/load-watchdog.service` and initramfs inclusion to load `softdog` before systemd PID 1 begins petting via `RuntimeWatchdogSec=60s`.
- 🩺 **Full Fleet Verification Post-Reboot:**
  - Validated via `scripts/fleet-validate.sh`:
    - **Agni:** 20/20 containers running; Caddy ingress valid, AdGuard primary DNS answering on `.200` and `.100`, Tailscale 3/3 online.
    - **Prime:** 39/39 containers running (33 healthy, 0 failing); all ZFS pools `ONLINE` (0 errors; `orion` 76%, `andromeda` 30%, `boot-pool` 1%); Gluetun VPN, qBittorrent, and Seerr API responding.
    - **Legion:** 14/14 containers running; RTX 3060 Laptop GPU recognized across all 6 GPU containers (`immich_machine_learning`, `tdarr-node-legion`, `subgen`, `frigate`, `ollama`, `nvidia_gpu_exporter_legion`) with 0 errors; thermals 45–46 °C.
    - **Backhaul Throughput:** Agni ↔ Prime **115.0 MB/s**, Legion ↔ Prime **115.1 MB/s** (wire-speed Gigabit).
    - **Gatus:** 45/45 endpoints passing green.
    - **Home Assistant:** Reloaded Rack Strip (`01M2BEZX660FK5CXSF8KZNFH0N`); all 6 protected loads verified ON (`switch.rack_strip_mac`, `switch.rack_strip_legion`, `switch.rack_strip_agni`). Alexa bridge exposes 13 devices.

---

## 2026-11-15 — Agni recovery, watchdog resilience hardening & GPU container restoration

- 🩹 **Agni Root-Cause Remediation & Physical Recovery:**
  - Resolved full homelab network outage caused by Agni userspace execution lockup (kernel TCP stack accepted SYN-ACKs, but userspace daemons returned 0 bytes).
  - Physical power-cycle performed; all 20 containers returned to healthy state (Caddy reverse proxy, AdGuard primary DNS, Home Assistant, Vaultwarden, Tailscale).
  - Identified and masked failing user session crash loop `snap.firmware-updater.firmware-notifier.service` that occurred right at the freeze timestamp.
- 🛡️ **Agni Kernel & Watchdog Self-Healing Hardening:**
  - Enabled Linux kernel software watchdog (`softdog`) device driver (`/dev/watchdog0`) via `/etc/modules-load.d/watchdog.conf`.
  - Configured systemd manager watchdog heartbeat (`/etc/systemd/system.conf.d/watchdog.conf`) with `RuntimeWatchdogSec=60s` (pings every 30s) and `RebootWatchdogSec=5min`. Confirmed via `wdctl` that systemd continuously pets the watchdog timer.
  - Applied kernel panic resilience (`/etc/sysctl.d/99-fleet-resilience.conf`): `kernel.panic = 10` and `kernel.panic_on_oops = 1` to ensure automated reboot on panics. Explicitly maintained `kernel.hung_task_panic = 0` to safeguard against TrueNAS CIFS automount timeouts.
- ⚡ **Legion GPU Access Restored:**
  - Diagnosed `Failed to initialize NVML: Unknown Error` across `immich_machine_learning`, `tdarr-node-legion`, and `subgen` following an `unattended-upgrades` systemd reload.
  - Restarted all three containers; all 6 GPU containers on Legion re-linked to RTX 3060 Laptop GPU.
- 🩺 **Fleet-Wide Telemetry Green:**
  - Validated via `scripts/fleet-validate.sh`: Gatus **45/45** probes passing green, all Prometheus targets up, Home Assistant protected loads (6/6) and Alexa bridge (13 devices) operational, wire-speed Gigabit backhaul confirmed (Agni ↔ Prime **115.2 MB/s**, Legion ↔ Prime **115.2 MB/s**).

---

## 2026-11-01 — Gluetun VPN Singapore hardening, autonomous watchdog healing & dashboard updates

- 🛡️ **VPN Resilience:** Hardened Gluetun WireGuard tunnel on Prime with `WIREGUARD_PERSISTENT_KEEPALIVE_INTERVAL=25s` and pinned `SERVER_CITIES=Singapore` to prevent silent NAT state drops on Indian broadband connections.
- 🤖 **Autonomous VPN Watchdog (`vpn-watchdog`):** Enhanced `watchdog.sh` with active auto-healing. Daemon probes `http://localhost:8000/v1/publicip/ip` inside Gluetun every 60s; if unresponsive for 3 consecutive checks, it restarts Gluetun automatically and triggers cascading restarts for downstream dependents (`qbittorrent`, `seerr`) to restore networking.
- 🎨 **Homepage Dashboard:** Fixed broken Jellyfin widget on Homepage after Jellyfin 12+ API upgrade by adding `version: 2` (fixed 404 on `/emby/Items/Counts`, displaying live 157 Movies, 17 Series, 2,075 Episodes).
- 🔒 **Service Hardening:**
  - Disabled public registrations on Vaultwarden (`SIGNUPS_ALLOWED=false`).
  - Fixed FreshRSS domain configuration to `https://rss.lan.kkasbi.in`.
- 🩺 **Fleet Telemetry:** Added automated Gluetun, qBittorrent, and Seerr health checks into `scripts/fleet-validate.sh`.

---

## 2026-11-01 — Complete Audiobook Ecosystem deployment & library deduplication

- 📚 **Audiobook Automation (Chaptarr):** Deployed `chaptarr/chaptarr:latest` (.NET 10 successor to Readarr, port 8789) on Prime media stack. Integrated with Prowlarr categories 3030/7000 and qBittorrent.
- 🎧 **Streaming Server (Audiobookshelf):** Reorganized 124 audiobook titles into 54 standardized author/series folders on `/mnt/andromeda/media/audiobooks`. Configured Caddy reverse proxy (`abs.lan.kkasbi.in` and `abs.krynet.cc`) and verified API scan.
- 🤖 **Zero-Touch Ingestion (Libation Headless):** Deployed `rmcrackan/libation:latest` under `audiobookshelf-stack` on Prime with automated 6-hour sync. Standardized naming template `<has series#->{Series}/{Series} - {Series Number} - {Title}/{Title} - {Series Number}`.
- 🧹 **Library Hygiene & Deduplication:** Marked 110 kids (Peppa Pig) and unwanted titles as deleted in `LibationContext.db` (`IsDeleted = 1`) to suppress re-downloads, and deduplicated on-disk library using `scripts/audiobook-validate.py`.

---

## 2026-11-01 — Fleet throughput audit & EasyMesh backhaul bottleneck resolved

- 🔍 **Root-caused homelab 9-15 Mbps slowness:** Extensive empirical throughput matrix measured across all nodes.
  - Prime (wired directly to Archer BE400 in corridor): **745.4 Mbps** to Internet.
  - Personal Mac (Wi-Fi 7/6 160MHz to Archer BE400 in corridor): **630.5 Mbps** to Internet, **624.6 Mbps** direct to Prime (`:8992`).
  - Agni ↔ Legion (inside Archer AX10 switch): **946.0 Mbps** wire speed.
  - **The bottleneck:** Archer AX10 (office) ↔ Archer BE400 (corridor) Ethernet backhaul was auto-negotiating at **10BASE-T (10 Mbps)** when plugged into Orange LAN Port 4.
  - Because Caddy sits on Agni (`192.168.0.200`), all domain URLs (`*.lan.kkasbi.in`, Immich, OpenSpeedtest) traversed the 10 Mbps backhaul, throttling all services.
- 🛠️ **Physical Remediation:** Moved backhaul cable on Archer AX10 from Orange LAN Port 4 to the **Blue WAN Port**. Archer BE400 UI instantly reflected `Link Speed: 1000 Mbps (wired)`.
- ✅ **Post-fix verification across all permutations:**
  - Agni ↔ Prime: **944 Mbps** (was 8.9 Mbps — 105x speedup)
  - Legion ↔ Prime: **945 Mbps** (was 9.1 Mbps — 103x speedup)
  - Mac ↔ Agni: **806 Mbps** (was 8.8 Mbps — 91x speedup)
  - Mac ↔ Legion: **818 Mbps** (was 8.4 Mbps — 97x speedup)
  - Caddy Reverse Proxy (`ospt.lan.kkasbi.in`): **572–610 Mbps** (was 7.9 Mbps — 73x speedup)
  - Internet on Agni / Legion: **684–755 Mbps** (was 8.3 Mbps — 90x speedup)
  - Fleet latencies: Wired 1.0–1.4 ms; Wi-Fi 5.8–8.3 ms; DNS 1–6 ms.
- Fully documented in [`docs/2026-11-NETWORK-SPEED-AND-TOPOLOGY-AUDIT.md`](../2026-11-NETWORK-SPEED-AND-TOPOLOGY-AUDIT.md).

---

## 2026-11-01 — Gluetun VPN Singapore hardening, autonomous watchdog healing & dashboard updates

- 🛡️ **VPN Resilience:** Hardened Gluetun WireGuard tunnel on Prime with `WIREGUARD_PERSISTENT_KEEPALIVE_INTERVAL=25s` and pinned `SERVER_CITIES=Singapore` to prevent silent NAT state drops on Indian broadband connections.
- 🤖 **Autonomous VPN Watchdog (`vpn-watchdog`):** Enhanced `watchdog.sh` with active auto-healing. Daemon probes `http://localhost:8000/v1/publicip/ip` inside Gluetun every 60s; if unresponsive for 3 consecutive checks, it restarts Gluetun automatically and triggers cascading restarts for downstream dependents (`qbittorrent`, `seerr`) to restore networking.
- 🎨 **Homepage Dashboard:** Fixed broken Jellyfin widget on Homepage after Jellyfin 12+ API upgrade by adding `version: 2` (fixed 404 on `/emby/Items/Counts`, displaying live 157 Movies, 17 Series, 2,075 Episodes).
- 🔒 **Service Hardening:**
  - Disabled public registrations on Vaultwarden (`SIGNUPS_ALLOWED=false`).
  - Fixed FreshRSS domain configuration to `https://rss.lan.kkasbi.in`.
- 🩺 **Fleet Telemetry:** Added automated Gluetun, qBittorrent, and Seerr health checks into `scripts/fleet-validate.sh`.

---

## 2026-11-01 — Complete Audiobook Ecosystem deployment & library deduplication

- 📚 **Audiobook Automation (Chaptarr):** Deployed `chaptarr/chaptarr:latest` (.NET 10 successor to Readarr, port 8789) on Prime media stack. Integrated with Prowlarr categories 3030/7000 and qBittorrent.
- 🎧 **Streaming Server (Audiobookshelf):** Reorganized 124 audiobook titles into 54 standardized author/series folders on `/mnt/andromeda/media/audiobooks`. Configured Caddy reverse proxy (`abs.lan.kkasbi.in` and `abs.krynet.cc`) and verified API scan.
- 🤖 **Zero-Touch Ingestion (Libation Headless):** Deployed `rmcrackan/libation:latest` under `audiobookshelf-stack` on Prime with automated 6-hour sync. Standardized naming template `<has series#->{Series}/{Series} - {Series Number} - {Title}/{Title} - {Series Number}`.
- 🧹 **Library Hygiene & Deduplication:** Marked 110 kids (Peppa Pig) and unwanted titles as deleted in `LibationContext.db` (`IsDeleted = 1`) to suppress re-downloads, and deduplicated on-disk library using `scripts/audiobook-validate.py`.

---

## 2026-10-07 — re-verified before publishing the handoff

- ✅ **pCloud incident resolved** — all three backup checks `up` with pings today; Legion logs
  `Healthcheck: SUCCESS`; no `Revoked` errors in 48 h. (Owner re-authorized.)
- ✅ **Gatus 44/44** — Legion Thermals cleared; CPU 69 °C at load 0.29 with `subgen` still stopped.
- 🔴 **Wifi Socket offline** since 2026-10-06 20:34 UTC — no ping, 6668 closed. Owner power-cycle.
- A single `fleet-validate` DNS timeout against Agni did not reproduce (3/3 retries answered) —
  the DNS probe now retries once before reporting FAIL.
- **Personal Mac checked for the first time:** SSH ✅, `python3`/`dig` ✅, no `~/.ha/token`, no skill
  links, git identity = owner's personal address (as in 13 existing commits — the docs no longer demand
  the noreply address there).
- Legion `sudo` files still not installed.

---

## 2026-11-01 — Gluetun VPN Singapore hardening, autonomous watchdog healing & dashboard updates

- 🛡️ **VPN Resilience:** Hardened Gluetun WireGuard tunnel on Prime with `WIREGUARD_PERSISTENT_KEEPALIVE_INTERVAL=25s` and pinned `SERVER_CITIES=Singapore` to prevent silent NAT state drops on Indian broadband connections.
- 🤖 **Autonomous VPN Watchdog (`vpn-watchdog`):** Enhanced `watchdog.sh` with active auto-healing. Daemon probes `http://localhost:8000/v1/publicip/ip` inside Gluetun every 60s; if unresponsive for 3 consecutive checks, it restarts Gluetun automatically and triggers cascading restarts for downstream dependents (`qbittorrent`, `seerr`) to restore networking.
- 🎨 **Homepage Dashboard:** Fixed broken Jellyfin widget on Homepage after Jellyfin 12+ API upgrade by adding `version: 2` (fixed 404 on `/emby/Items/Counts`, displaying live 157 Movies, 17 Series, 2,075 Episodes).
- 🔒 **Service Hardening:**
  - Disabled public registrations on Vaultwarden (`SIGNUPS_ALLOWED=false`).
  - Fixed FreshRSS domain configuration to `https://rss.lan.kkasbi.in`.
- 🩺 **Fleet Telemetry:** Added automated Gluetun, qBittorrent, and Seerr health checks into `scripts/fleet-validate.sh`.

---

## 2026-11-01 — Complete Audiobook Ecosystem deployment & library deduplication

- 📚 **Audiobook Automation (Chaptarr):** Deployed `chaptarr/chaptarr:latest` (.NET 10 successor to Readarr, port 8789) on Prime media stack. Integrated with Prowlarr categories 3030/7000 and qBittorrent.
- 🎧 **Streaming Server (Audiobookshelf):** Reorganized 124 audiobook titles into 54 standardized author/series folders on `/mnt/andromeda/media/audiobooks`. Configured Caddy reverse proxy (`abs.lan.kkasbi.in` and `abs.krynet.cc`) and verified API scan.
- 🤖 **Zero-Touch Ingestion (Libation Headless):** Deployed `rmcrackan/libation:latest` under `audiobookshelf-stack` on Prime with automated 6-hour sync. Standardized naming template `<has series#->{Series}/{Series} - {Series Number} - {Title}/{Title} - {Series Number}`.
- 🧹 **Library Hygiene & Deduplication:** Marked 110 kids (Peppa Pig) and unwanted titles as deleted in `LibationContext.db` (`IsDeleted = 1`) to suppress re-downloads, and deduplicated on-disk library using `scripts/audiobook-validate.py`.

---

## 2026-10-05 — handoff docs; two new incidents found while re-verifying

- **Created `docs/handoff/`** (this folder), the `session-handoff` skill and scripts/link-skills.sh;
  `AGENTS.md` now opens with the handoff pointer and the upkeep rule.
- 🔴 **pCloud access token revoked** — `backup-legion` failed 12:09 IST. All three nodes share the token
  (same hash), so Agni and Prime will fail on their next runs. Owner re-auth required (`HANDOFF.md` §3.1).
- 🔴 **Gatus "Legion Thermals" fired** — its first real alert. Cause: `subgen` ran a 13.5 h GPU
  transcription (the backlog from when it had no GPU): CPU 97 °C, GPU 100 % / 90 °C. **`subgen`
  stopped 14:45 UTC.** GPU fell to 81 °C within 3 min; CPU stayed 84 °C at load 0.5 → cooling hardware.
- PS5 plug is back on the LAN (owner power-cycle); its integration now loads.
- Legion `sudo` files still not installed.

## 2026-10-03 — credentials, ping UUIDs, healthchecks; PRs #61–#65 merged

- **Frigate camera credentials → Portainer stack env** (`FRIGATE_CAM_*`). Done on Legion by a script
  that never printed or exported a credential. **Verified:** substituting the values back into the
  placeholder config reproduced the live file **byte-for-byte** before anything was written; after the
  redeploy all three go2rtc streams answered via `ffprobe` and through HA's camera proxy; the
  hardcoded `FRIGATE_RTSP_PASSWORD` fallback is gone. Frigate rewrote `version: 0.17` → `0.17-0`; the
  repo carries the migrated form.
- **Backup ping UUIDs → stack env** on Prime and Agni. **Verified:** Compose recreated *nothing* — the
  re-rendered config was byte-identical, which proves the variable resolved (an empty value would have
  changed the command).
- **Healthchecks on Prime's `dozzle-agent`, `node-exporter`, `docker-socket-proxy`** — each command first
  exec'd inside the live container. All three reached `(healthy)`; untouched services kept their uptime.
- **Memory-limit rollout dry-run** — 45 services / 24 stacks; plan in `PLAN.md`. Awaiting owner "yes".
- Slip recorded: one command's `ssh` inside `$(…)` swallowed a heredoc, so a script silently did
  nothing (caught because it printed nothing). Use `ssh -n` in command substitutions.

## 2026-10-02 — Legion thermals, HA cleanup, new probes

- **Root cause of weeks at 95–100 °C:** every GPU container had **lost the GPU** after the 09-30
  `unattended-upgrade` (daemon-reload → `Failed to initialize NVML: Unknown Error`) and was running on
  the CPU; plus Frigate's three NVDEC decoders held the GPU in P0 at 33 W. Restarted the five
  containers; paused Frigate's cameras. **Verified:** CPU 96 → 73 °C, GPU 88 → 65 °C (P8, 13 W), throttle
  events/30 s ~3000 → 13. The `fan_mode` hypothesis was **wrong** — the write is ignored on this model.
- Staged `51kernel-hold-for-nvidia` and `71-nvidia-dev-char.rules` on Legion `/tmp` (owner `sudo`).
- **Gatus 41 → 44:** Frigate NVR, Legion GPU (body check — the exporter answered 200 with *no* GPU
  metrics for two days), Legion Thermals (15-min average > 90 °C **or** sensor absent). Failure
  direction proven with a no-alert canary at 50 °C.
- **Tuya cloud config entry deleted** (−50 entities, −7 devices) and orphan
  `script.broadcast_announcement` removed. **Verified** against a row-counted backup: 1077 → 1026
  entities exactly; `protected` 6/6 on. Both device-rename items were already done.
- `drift-check.sh` now masks secrets in diffs (it had printed a live password fallback) and covers
  Frigate's config.
- 55 merged GitHub branches deleted (merged **and** unmoved since merge); 3 kept for owner.

## 2026-09-27/28 — two-day power outage; recovery

- All three nodes restarted by the owner. Damage: **7 containers failed to START** (exit 128,
  `RestartCount=0`), which Docker never retries. Legion: kernel `7.0.0-34` (unattended-upgrade, 09-25)
  had no NVIDIA module → all GPU containers dead. Agni: booted 8 min before Prime → an SMB automount
  failed under copyparty.
- Prime's backup **succeeded** but its ping was lost (sent 3 min after boot, before Tailscale routed
  `hc.krynet.cc`) → ping URLs moved to `hc.lan.kkasbi.in`.
- Owner installed the `-34` NVIDIA module and rebooted Legion (09-28).
- **Added `scripts/fleet-validate.sh`** and `fleet-health/reference/post-outage.md` (#60). Replayed
  against the broken fleet it reported all 16 real findings.

## 2026-09-03 → 21 — the September work (PRs #39–#59)

Phase 1 disk reclaim (realised only as ZFS snapshots aged out) · 12 ghost stacks archived/deleted ·
19 secrets out of git · all three DNS name forms served · alerting tiered and canary-proven ·
`drift-check.sh` · `vpn-watchdog` · automations 14 → 8 · Phase 7 Tuya → local · dashboards rebuilt ·
Legion backup dead-man switch. One row per item, with the reason it mattered: `PLAN.md` §2.
