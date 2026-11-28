# 🔥 Agni return plan — after the SSD replacement

**Written:** 2026-11-28 by the reviewer session, right after Agni's retirement (P8).
**Status:** plan only (mirrors ai-docs `10-AGNI-RETURN-PLAN.md`). Nothing here runs until the owner decides on a role (§2) and the new SSD is in.

## 0. Facts this plan rests on (measured 2026-11-28)

| Fact | Detail |
|---|---|
| Hardware | Intel N150 (4C), 15.4 GiB RAM, mini PC, powered via Rack Strip **S4** → Resonate router UPS (only Agni is on that UPS) |
| What failed | YC ELECTRONIX 512 GB NVMe, **Maxio MAP1202 DRAM-less** controller. Root went `emergency_ro` on Nov 23 ~09:47 IST. By Nov 28 it **returned zeros silently** on reads (no I/O error) |
| Old data | **Never restore anything from the dying disk, from `agni-import/extract`, or from pCloud `Krynet-Agni-final-20261128`.** All three contain zero-filled files. The last *true* copy is pCloud `Backups/Krynet-Agni` (Nov 22 20:35 UTC). Historical reference only — every service that lived on Agni now runs elsewhere |
| Power cost | Rack-strip night mean with all three servers was **54.8 W** (`08-ENERGY-BASELINE.md` (ai-docs, `home-server/2026-11-fleet-consolidation/`)). Agni plus the UPS-loss share is the delta to measure after unplugging (P11) |
| Today's fleet | Prime = core, ingress, DNS primary, vault, monitoring. Legion = HA + Matter, DNS secondary, GPU. **Nothing depends on Agni.** |

## 1. Before Agni comes back — security clean-up (do now, independent of the role)

1. **Remove the retired node's SSH key from your Git host account** once its replacement key exists (or immediately if the old SSD ever leaves your possession). Until then keep the old SSD physically locked away or destroyed; its private key is unencrypted on it.
2. **Old SSD disposal.** It holds plaintext secrets: `.smbcredentials`, SSH keys, HA tokens, stack envs, the Vaultwarden DB. **Do not reuse, sell or bin it intact.** Physically destroy it (drill through the NAND packages), or store it labelled in a drawer. A "secure erase" on a failing Maxio controller cannot be trusted.
3. Credentials that lived on Agni were already rotated or are being rotated: AdGuard admin (done), HA backup encryption key (done), Portainer tokens and the Frigate RTSP password (open, owner list). Add any other secret Agni's `.smbcredentials` held: the Prime SMB user password → rotate it in TrueNAS.

## 2. Choose a role (owner decision) — recommendation first

| Option | What Agni does | Power | Value | Risk / effort |
|---|---|---|---|---|
| **R1 — "Sentinel" (recommended)** | External watchdog for the 2-node fleet: a tiny Gatus that probes Prime + Legion and alerts **directly** (Discord/Telegram, not via Gotify on Prime). Weekly **restore drills**: pull the latest Vaultwarden snapshot + HA backup from pCloud, verify integrity, report to Healthchecks. **Second Tailscale subnet router** for `192.168.0.0/24` (Tailscale fails over between routers) | ~8–12 W | Closes two long-open gaps: "Gatus can't detect its own death" and "no restore has ever been tested". Removes Prime as the single tailnet entry point | Low. No household service depends on it, so it can fail without harm |
| R2 — Take HA + Matter + secondary DNS back from Legion | Agni becomes the always-on smart-home node; Legion becomes a GPU-only box that could be powered down or put on a schedule | Agni ~10 W vs Legion's always-on draw | Matches the earlier idea of "moving one server out (maybe Legion)" and the energy goal. HA no longer depends on a laptop with chronic thermal issues | Medium. A second HA cutover (one-way door), Alexa re-discovery, emulated_hue IP change. **Only after P11 shows what Legion actually costs** |
| R3 — Cold spare | Powered off, imaged and ready. Restore target if Prime or Legion dies | 0 W | Insurance at zero running cost | Lowest. Needs a quarterly power-on to patch it |
| R4 — Sell it | — | 0 W | Some cash back | Lose the spare |

**Recommendation:** **R1 now**, and revisit **R2** after the P11 energy numbers exist. R1 is cheap, independent and adds resilience that the 2-node design lacks today. R2 is a real architecture change and should be data-driven.

## 3. SSD choice (avoid a repeat)

- **Avoid** DRAM-less Maxio-controller drives (the failed one) and no-name "YC/OEM" drives.
- **Prefer** a drive with its own DRAM cache, or a well-proven HMB design from a major vendor. Endurance ≥ 300 TBW. NAS/endurance lines are ideal for 24/7 duty. Examples: WD Red SN700 (DRAM, NAS-rated), Samsung 990 Pro / 980 Pro, Kingston KC3000. Capacity: **500 GB is plenty** (Agni held < 5 GB of app data).
- Check the mini PC's M.2 slot first: 2280 length, PCIe gen, single-sided vs double-sided clearance.

## 4. Bring-up runbook (when the SSD is in)

**A0 — Hardware burn-in (owner, ~½ day)**
1. Install the SSD. BIOS: *Restore on AC power loss = Power On*. Update the BIOS if the vendor has a fix for N150 C-state hangs.
2. **memtest86+ one full pass** (Agni's RAM was never tested either).
3. Boot Ubuntu 24.04 LTS Server (minimal) from USB.

**A1 — Base OS (agent, owner sudo)**
1. Hostname `agni`, user `agni` (uid 1000), SSH key-only. **Generate a NEW key** (`ssh-keygen -t ed25519 -C agni-2027`) and register it **read-only**: a repo deploy key, not an account key.
2. Router: keep the DHCP reservation `192.168.0.200`.
3. Resilience. Re-apply **only what is still needed** and test each:
   - softdog watchdog + `RuntimeWatchdogSec=60s`, `kernel.panic=10`, `panic_on_oops=1` (the 2026-11-22 files, from the home-server repo history).
   - **NVMe APST workaround (`nvme_core.default_ps_max_latency_us=0`) is NOT needed on a non-Maxio drive.** Start without it.
   - `intel_idle.max_cstate=1` / `pcie_aspm=off`: start **without** them. Add them back only if a hang is reproduced (they cost idle power).
4. Reduce SSD wear: zram swap instead of a swap file, `noatime`, journald `SystemMaxUse=200M`.
5. `smartmontools`: `smartd` with weekly short and monthly long tests, mailing the owner. `unattended-upgrades` with the same kernel-hold logic as Legion only if NVIDIA is ever installed (it won't be).

**A2 — Fleet membership (agent)**
1. Docker CE + **Portainer agent** → add it in Prime's Portainer as a new endpoint (`agni-node`). Record the endpoint id in AGENTS.md.
2. Tailscale as a host package. Re-use the machine name `agni-server` (the old node was removed 2026-11-28). For R1: `--advertise-routes=192.168.0.0/24`, then approve the route in the admin console so it becomes the **standby subnet router** behind Prime.
3. Sensors: `node_exporter`, `cadvisor` (`--housekeeping_interval=15s --docker_only=true`), `dozzle-agent`. Add the Prometheus job `agni` and Gatus probes. Extend `fleet-validate.sh` and `drift-check.sh` with the new endpoint id.

**A3 — 7-day soak**: `fleet-validate.sh` daily, SMART, temps, no watchdog resets, no RO remounts.

**A4 — Deploy the chosen role**
- **R1 Sentinel**:
  - `gatus` stack on Agni with ~10 probes: Prime Caddy, Prime AdGuard `:53`, Vaultwarden `/alive`, HA `:8123`, Legion AdGuard, Prime Portainer, Healthchecks. Alerts go to **Discord/Telegram directly**.
  - A Healthchecks check *for the sentinel itself*. Prime's Healthchecks then notices if the sentinel dies, and the sentinel notices if Prime dies.
  - `restore-drill` cron (weekly, Sunday 05:00): rclone pull the newest `db_*.sqlite3` from `pcloud:Backups/Krynet-Prime/Configs/vaultwarden/`, run `PRAGMA integrity_check`, count ciphers (expect ≥ 727), do the same for the newest HA backup tar (`tar -tzf` + size), then ping Healthchecks `/fail` on any mismatch. **Read-only against pCloud; never writes back.**
- **R2 HA move**: reuse `07-P6-CUTOVER-RUNBOOK.md` (private planning notes) in reverse. `scripts/ha-baseline.sh` before and after, stop via the HA API, deploy on Agni, flip the Caddy `@ha` upstream to `192.168.0.200:8123`, set emulated_hue `host_ip`/`advertise_ip` to `.200`, run Alexa "discover devices". AdGuard secondary moves to Agni → the router's secondary DNS changes to `.200`. Remove Agni's socket from the `protected` label first, and add it back once Agni becomes critical again.

**A5 — Docs (same PR discipline)**
- home-server: `stacks/agni/` (new, *not* the archived 2026-11 set), AGENTS.md fleet table, the `krynet-fleet` skill, README, `docs/AGNI-SERVER.md` (new "Gen 2" section).
- KryNet-Homelab: the sanitized mirror of the same.
- `~/.claude/CLAUDE.md` fleet table (owner approves).
- Energy: re-measure Rack Strip S4 per `08-ENERGY-BASELINE.md` (ai-docs, `home-server/2026-11-fleet-consolidation/`).

## 5. What NOT to do

- Do not restore Agni's old `/home/agni/apps/docker`. Every service moved, and the old copy is zero-filled in places.
- Do not make Agni critical again (DNS primary, ingress, vault) without a second SSD or a tested restore path. The 2-node design deliberately put the critical services on Prime's mirrored ZFS.
- Do not run two Home Assistant instances at once. That includes R2: stop one before starting the other.
