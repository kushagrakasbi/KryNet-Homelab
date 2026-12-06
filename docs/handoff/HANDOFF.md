# 🔁 Agent handoff — start here

**Last verified:** 2026-12-02 ~22:30 IST (Gatus 46/46, Homepage revamp, sde evidence), from the personal Mac; the §2 table below was last fully re-measured 2026-11-28.
Every figure below was measured then, not carried forward.
> 📝 **DRAFT for the consolidation PR (3 → 2 nodes).** Agni's services are all moved; the box is still powered
> on and idle until the owner's go (P8.1). Migration detail: the maintainer's private planning notes.
**Updated by:** the agent that last touched the fleet. **If you change anything, update this file
before you stop.** Rule and checklist: the `session-handoff` skill.

This folder is the single place where the *state of the work* lives:

| File | What it holds | Update when |
|---|---|---|
| **`HANDOFF.md`** (this) | Current state, open incidents, what is waiting on whom | every milestone, and before you stop |
| [`PLAN.md`](PLAN.md) | The overall plan: what is done, what is left, in what order, and **why** | priorities change or an item lands |
| [`PROGRESS.md`](PROGRESS.md) | Dated log, newest first: what was done and how it was verified | every milestone |
| [`RESUME-PROMPT.md`](RESUME-PROMPT.md) | A paste-in prompt that gets a fresh agent going | the "do next" list changes |
| [`TRAPS.md`](TRAPS.md) | Things that produced a **false reading** and cost real time | you hit a new one |

Evergreen contracts live elsewhere and outrank this folder for their subject:
`AGENTS.md` (fleet rules), docs/SMART-HOME-DEVICE-INVENTORY.md (smart-home contract),
`.agents/skills/*` (how-to).

---

## 1. Read order for a fresh agent

1. **This file** — sections 2–5 are the state and the queue.
2. [`TRAPS.md`](TRAPS.md) — 10 minutes now saves an hour later.
3. `AGENTS.md` — especially *Where you are working from*, which decides what is possible at all.
4. [`PLAN.md`](PLAN.md) — only when picking the next item.
5. The skill for the area you touch (`fleet-health`, `portainer-ops`, `homeassistant-ops`,
   `backup-dr`, `caddy-proxy`, `krynet-fleet`, `personal-transfer`, `session-handoff`).

**First command, always** — from the repo root, on either machine:

```bash
scripts/fleet-validate.sh      # ~10 s, read-only. 0 healthy / 1 findings / 2 something unchecked
```

Compare its output with section 2. Anything new is either your first task or a correction to this file.

---

## 2. State of the fleet (verified 2026-11-28, two nodes)

| | State |
|---|---|
| Nodes | **Prime** `192.168.0.100` (core, ingress, DNS, vault, monitoring, storage) + **Legion** `192.168.0.150` (Home Assistant, Matter, secondary DNS, GPU). 🔥 Agni `192.168.0.200` is **retired**: idle, powered on until P8.1 |
| Containers | Prime **47/47** running · Legion **15** running · Gatus **46/46** (2026-12-02, post-soak checks live) |
| ZFS | all pools `ONLINE`, 0 errors; `orion` 76 %, `andromeda` 30 %, `boot-pool` 1 %. Boot SSD (single DRAM-less Crucial BX500) SMART **extended test passed** 2026-11-28. Prime had unclean boots on Nov 21 and 23 and has **no UPS data link** |
| DNS | router primary `192.168.0.100`, secondary `192.168.0.150` (Legion AdGuard, synced from Prime). Rewrites → `192.168.0.100`. Cloudflare public: `*.kkasbi.in`/`*.lan.kkasbi.in` → `.100`, `*.krynet.cc` → `100.102.169.42`. Tailscale split DNS → `100.102.169.42` |
| Ingress | Caddy on **Prime** (host network, `/mnt/andromeda/apps/caddy/Caddyfile`); `ha` upstream = `192.168.0.150:8123` |
| GPU (Legion) | kernel hold + NVIDIA udev rule installed; `immich_machine_learning`, `tdarr-node-legion` (pinned **3.04.00**, same as the server), `subgen`, `nvidia_gpu_exporter` all `see the GPU` |
| Home Assistant | on **Legion** (stack 88, `2026.10.4`, Matter server pinned by digest, no Matter nodes commissioned) · 542 entities, 138 unavailable · 3/8 automations on · `protected` loads on · 41/49 integrations loaded (the other 8 are physically-off devices) · emulated_hue 13 lights · automatic backups daily, keep 7 |
| Backups | `backup-prime`, `backup-legion` and the Healthchecks pings work again after the DNS fix; Vaultwarden has an atomic daily snapshot (TrueNAS cron 02:30). `RClone Agni` check is **paused** |
| Backhaul | Legion ↔ Prime ~114 MB/s (wire-speed Gigabit; re-tested 2026-12-02, one 47.5 MB/s dip was a one-off) |
| Cameras | go2rtc (stack 90, Legion, `127.0.0.1:8554`/`:1984` only) feeds HA; Frigate stopped **2026-12-02 23:22:27 IST**; tplink camera entities recovered, `alert_camera_down_6h` is on; KryNet dashboards are five tabs (Home, Rooms & Lights, Cameras, Energy, System) |
| Homepage | v2.9.1 (pinned), two tabs, live config identical to `config/homepage/` (PR #95); rollback image `homepage:pre-2026-12-02` |
| VPN & Downloaders / Audiobooks | unchanged: Gluetun + `vpn-watchdog`, Audiobookshelf, Chaptarr, Libation |

---

## 3. 🔴 Open incidents — handle these first

### 3.1 Agni retirement is not finished
Agni is idle but powered. Remaining (owner = 👤): P8.1 power off and unplug 👤 · remove `agni-server` from the tailnet 👤 ·
rename `switch.rack_strip_agni` (its `protected` label was removed 2026-11-28) and switch socket S4 off once Agni is unplugged (owner ok) · delete Agni's staging dirs on Legion,
the `@pre-v3-20261128` ZFS snapshots and the shredded migration env after the soak. Do **not** reboot Agni first.

### 3.2 Wifi Socket is off the network (since 2026-10-06)
`switch.wifi_socket_vaku` / `switch.wifi_socket_usb` are `unavailable`; `192.168.0.17` answers neither ping nor TCP 6668
(`tuya_local` error 905). A power-cycle fixed it before. **Owner: power-cycle the socket.**

### 3.3 Legion runs hot — chronic, partly hardware
CPU 69–84 °C at load ~0.2–0.5 points at airflow. **Owner: physically inspect Legion** (vents, fans, dust).
`fan_mode` cannot be changed on this model. Frigate is removed (2026-12-02) and `subgen` is idle until decided.
The rack strip that powers Legion also powers the Mac and the old Agni socket: if that strip drops, Legion goes with it.

### 3.4 Prime resilience (from the consolidation review)
Prime now carries everything: unclean boots on Nov 21 and 23, single boot SSD, non-ECC RAM, no UPS data link.
Open: memtest pass (owner), TrueNAS config export (owner), UPS USB/NUT (owner), mirror the boot pool (decision), scrubs. Plan P9.

### 3.5 sde (SATA link) is still bad — fix due this weekend
Link `ata5` stays at **1.5 Gbps** (1004 re-links in 23 h, `UDMA/33`); `Power_Cycle_Count` 20682 on 2026-12-02. Pools are ONLINE with 0 errors and the last scrubs (Nov 30) were clean.
Owner replaces the cable/port this weekend, then runbook §4 (`ai-docs` sde cable-fix runbook) after a reviewer GO. **If not fixed by Sun Dec 6, Sunday's 23:00 scrubs are skipped** (owner yes, Dec 2; reviewer checks at 21:33).
Scrub thresholds stay at **5** until clean scrubs on a good link. Do not touch `sde`, the scrub tasks or the thresholds without the reviewer.

---

## 4. Waiting on the owner — do not proceed without an explicit "yes"

| # | Decision | Recommendation | Ready to run |
|---|---|---|---|
| 1 | **Memory limits** on services in the stacks | Yes, but re-run the dry run first (data moved) — plan in [`PLAN.md`](PLAN.md#memory-limits-rollout) | dry run needed |
| 2 | Pin the **Tdarr server** (media-stack, Prime) to `3.04.00`; move node and server together | Yes — a media-stack redeploy pulls images and can break the node again | Portainer PUT |
| 3 | Delete 3 leftover GitHub branches (`chore/pr-workflow-connectivity-test`, `feat/media-pipeline-automation`, `fix/homepage-ha-widget-token`) | Yes | Git |
| 4 | ~~Resume Frigate detect + record~~ | **Moot:** Frigate was removed 2026-12-02 (cameras are plain go2rtc + HA, no detection). Delete Frigate's data dir `legion:/home/legion/apps/docker/frigate` (about 145 MB) only on an explicit owner yes | Git / ssh |
| 5 | Resume `subgen` | On-demand nightly window, or remove (decision D5) | `docker start subgen` |
| 6 | Buy a 2nd SSD to mirror Prime's boot pool; Agni's future (cold spare or sell) | Yes / owner's call | purchase |

Owner items from 2026-12-02 (no decision needed, nothing for an agent to do first):
- **Enter the latest electricity bill** in `input_number.bill_units`, `input_number.bill_amount` and `input_datetime.bill_period_end` (Energy → Tariff on the hub). The bill period end is Aug 21, 103 days old, so `sensor.effective_energy_rate` and `sensor.metered_cost_today` publish unknown (they refuse a bill older than 60 days).
- **Entrance Light** (`192.168.0.130`, `tuya_local`) and **Water Purifier** (`192.168.0.134`, WiZ) are off the LAN: check power and plugs.
- **`binary_sensor.metered_plug_reading_stale` is a false positive**: it flags `sensor.ps5_current_consumption` because the PS5 is off and a constant 0.0 W never updates `last_updated`. A fix (use `last_reported`, or skip a plug whose switch is off) is a decision for the owner.
- **Rack socket 4** (`switch.rack_strip_agni`, Agni retired) can be switched off once the owner confirms Agni is unplugged (P8.1).

Also owner-only, no decision needed: §3.2 Wifi Socket power-cycle · §3.3 Legion airflow · rotate the credentials in git history
(Portainer tokens first) and the Frigate RTSP password that leaked into a transcript · camera firmware on `.30`/`.87` ·
WAN-outage test · nucleus September import · re-enter `bill_units`/`bill_amount` monthly · monthly manual Legion kernel/NVIDIA
update with the module check (`fleet-health` skill) because the kernel hold blocks security kernels.

---

## 5. What to do next (agent work, no owner input needed)

1. Re-run `fleet-validate.sh`; reconcile with §2–3. (Known red until retuned: `RClone Agni` check, `automations on 3/8` expectation, the 8 physically-off integrations.)
2. The **first restore test**: a backup is a hypothesis until restored (`backup-dr` skill). Vaultwarden snapshots and HA backups now exist.
3. Gatus cannot detect its own death: add an external dead-man (PLAN P1).
4. Schedule `drift-check.sh` on the personal Mac via `launchd` (PLAN P1).
5. Review tracks never started: T2, T4, T5, T7, T8, T9, T11 (PLAN §4).

---

## 6. Where things are

### Machines

| Machine | Path | Role for the agent |
|---|---|---|
| **Personal Mac** (`personal-mac`, `192.168.0.49`) | `~/Projects/home-server` | Holds the Portainer tokens and pushes to GitHub. **Sleeps** — then SSH times out while ping still answers |
| Work laptop | `~/Work/Repos/personal/home-server` | Can SSH the fleet on the home LAN; **cannot** push or reach `*.krynet.cc` |

**Mac facts:** SSH to both nodes ✅ · `python3`, `dig` ✅ · **no `~/.ha/token`**
(so `fleet-validate.sh` SKIPs the HA section there until the owner creates one) · **no `.claude/skills`
links yet** — run scripts/link-skills.sh after pulling · git identity is the owner's personal address.

Capability table: `AGENTS.md` → *Where you are working from*. 🔴 **On the personal Mac you push directly**
— the `personal-transfer` skill is for the work laptop only.

### Portainer stacks (id → name)

| Endpoint | Instance | Stacks |
|---|---|---|
| **2** Prime | `https://portainer.lan.kkasbi.in` (`prime_token`) | 9 immich · 39 tailscale · 49 media-stack · 57 dns-stack · 61 freshrss · 62 paperless-ngx · 64 speedtest-stack · 67 rclone-stack · 68 monitoring-sensor · 69 audiobookshelf-stack · 70 jellystat · 72 nucleus · 73 vpn-watchdog · 74 vaultwarden-stack · 75 copyparty-stack · 76 monitoring-stack · 77 dashboard-stack · 78 ai-web *(stopped until P12)* · 79 caddy-stack |
| **12** Legion | same Portainer, agent `192.168.0.150:9001` | 80 adguard-stack · 81 monitoring-sensors · 82 tailscale · 83 rclone-stack · 84 immich-ml · 85 tdarr-node · 86 subgen · 87 frigate · 88 homeassistant |

Agni's Portainer (endpoints 4 and 6) died with Agni; its stack ids 6–31 no longer exist.

🔴 **Stacks are NOT git-backed.** Portainer holds its own copy; merging a PR changes nothing until the
content is pushed through the API. Diff afterwards with `drift-check.sh`.

### Live files that are not stacks

| What | Where |
|---|---|
| Caddyfile | `prime:/mnt/andromeda/apps/caddy/Caddyfile` — write with `scripts/prime-put-file.sh`, validate with `scripts/prime-exec.sh caddy caddy validate …` first (`caddy-proxy` skill) |
| Gatus config | `prime:/mnt/orion/apps-config/gatus/config/config.yaml` — **hot-reloads**; the Gatus image has no shell |
| AdGuard (Prime, origin) | `prime:/mnt/orion/apps-config/adguardhome/` · replica `legion:/home/legion/apps/docker/adguard/` (synced every 10 min) |
| HA config | `legion:/home/legion/apps/docker/ha/config/` — `check_config` exits 0 on warnings, grep `WARNING`; HA native backups in `…/config/backups` |
| go2rtc config | `legion:/home/legion/apps/docker/go2rtc/go2rtc.yaml` (repo `config/go2rtc/`) — loopback only, credentials come from stack env. Frigate's old dir `legion:/home/legion/apps/docker/frigate` is kept until the owner says to delete it |
| Healthchecks DB | `prime:/mnt/orion/apps-config/healthchecks/config/hc.sqlite` — open with `?mode=ro` only |
| Vaultwarden | `prime:/mnt/orion/apps-config/vaultwarden/` — daily atomic snapshot `db_YYYYMMDD_*.sqlite3` from TrueNAS cron job 1 (02:30, 14-day prune) |

### Safety nets from the consolidation (delete when the owner agrees, after the soak)

| What | Where |
|---|---|
| ZFS snapshots `@pre-v3-20261128` (recursive) | `orion/apps-config`, `andromeda/apps` |
| Agni extract + tarball | `legion:/home/legion/apps/docker/agni-import/` · pCloud `Backups/Krynet-Agni-final-20261128` |
| Old partial copies | `legion:…/{ha.pcloud-partial-20261128,adguard.old-*,adguard-sync.old-*,agni-prime-staging}` |
| Rollback image | `legion` `tdarr_node:3.01.00-pre-p5` |
| Pre-adoption inspect JSON, Cloudflare before-TSVs | `~/.krynet-migration-env/` on the Mac (**contains secrets** — shred in P8) |

---

## 7. Rules that are easy to forget mid-task

- **Commit identity: never the work address.** The work laptop's global identity IS a work address, so
  its clone carries a local override (`<id>+kushagrakasbi@users.noreply.github.com`); the Mac's clone
  uses the owner's personal address (13 commits already). Check `git config --local user.email` before
  the first commit on any machine.
- **One branch per task, cut fresh off `main`. Never stack PRs** — GitHub does not retarget a PR when its
  base merges, and `main` silently misses it (happened with #45).
- **Production-warning block + explicit "yes"** before any destructive or bulk change (`AGENTS.md`).
- **No credentials in the repo, docs or chat** — env refs and placeholders only; read tokens into a
  variable, never to a file, never echoed.
- **Update this folder before you stop.** A session that ends without it forces the next agent to
  re-derive — and re-derive wrongly.
