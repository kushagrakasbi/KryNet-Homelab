---
name: backup-dr
description: >-
  Verifies 3-2-1 backup coverage, manages ZFS snapshots, and executes database
  disaster-recovery runbooks. Use when the user says "check the backups", "is <x>
  backed up", "restore <service>", "take a snapshot", before any destructive
  operation or migration, and whenever a new stateful service is added.
---

# 💾 KryNet 3-2-1 Backup & Disaster Recovery Skill

This skill provides procedures for auditing the multi-node backup architecture and executing disaster recovery runbooks across **Prime** and **Legion** (Agni was retired in 2026-11; its last state is in `pcloud:Backups/Krynet-Agni` and `Backups/Krynet-Agni-final-20261128`).

## 🔗 Source → this skill

| Feeds this skill | Sync when |
|---|---|
| scripts/nucleus-backup.sh | the backup target or schedule changes |
| docs/HOME-ASSISTANT-DISASTER-RECOVERY-AND-MIGRATION-RUNBOOK.md | the restore procedure changes |

When any of those change, re-read this skill and update it in the same PR.
Reverse check: `grep -l "<changed-file>" .agents/skills/*/SKILL.md`


---

## 🗺️ 3-2-1 Backup Topology

```
┌───────────────────┬───────────────────────────────┬────────────────────────────────────────┐
│ Node / Target     │ Layer 1: Local ZFS Snapshots  │ Layer 2: Encrypted pCloud Cloud Backup │
├───────────────────┼───────────────────────────────┼────────────────────────────────────────┤
│ **🌟 Prime**      │ 🟢 `orion/apps-config`        │ 🟢 `pcloud:Backups/Krynet-Prime` (12h)  │
│ (`.100`)          │ • Hourly (keep 3d)            │ • `/Configs` (Apps configs)            │
│                   │ • Daily (keep 14d)            │ • `/Apps` (Immich DB dumps, Paperless) │
│                   │ 🟢 `andromeda/apps`           │                                        │
│                   │ • Daily 02:00 (keep 14d)      │                                        │
│                   │ 🟢 `andromeda/media`          │                                        │
│                   │ • Weekly Sun 03:00 (keep 30d) │                                        │
├───────────────────┼───────────────────────────────┼────────────────────────────────────────┤
│ **⚡ Legion**      │ Host Ext4 NVMe Local Data     │ 🟢 `pcloud:Backups/Krynet-Legion` (12h) │
│ (`.150`)          │                               │ (Home Assistant config + native backups, AdGuard, Frigate, Tdarr; HA live DB excluded) │
└───────────────────┴───────────────────────────────┴────────────────────────────────────────┘
```

---

## 🛠️ Verification & Diagnostic Commands

### 1. Audit TrueNAS ZFS Snapshots & Cloud Sync
```bash
# Check snapshot tasks
ssh prime "midclt call pool.snapshottask.query | jq '.[] | {id: .id, dataset: .dataset, lifetime: \"\(.lifetime_value) \(.lifetime_unit)\", schedule: .schedule}'"

# Check Cloud Sync tasks
ssh prime "midclt call cloudsync.query | jq '.[] | {description: .description, direction: .direction, path: .path, enabled: .enabled}'"
```

### 2. Inspect 12-Hour Rclone Backup Logs
```bash
# Prime:
# docker on Prime needs sudo: read it via Portainer (endpoint 2) or Dozzle (logs.lan.kkasbi.in)
T=$(tr -d '[:space:]' < ~/.portainer/prime_token); curl -sk -H "X-API-Key: $T" "https://192.168.0.100:9443/api/endpoints/2/docker/containers/backup-prime/logs?stdout=1&stderr=1&tail=30" | LC_ALL=C tr -cd '\11\12\15\40-\176'

# Legion:
ssh legion "docker logs --tail 30 backup-legion"
```

### 3. Verify Remote pCloud Directory Contents
```bash
ssh legion "docker exec backup-legion rclone --config /config/rclone.conf lsd pcloud:Backups"
```

---

## 🚑 Disaster Recovery Runbooks

### Runbook 1: Immich Database Restoration
```bash
# 1. SSH into Prime
ssh prime "sudo -i"

# 2. Stop server to avoid active writes
docker stop immich_server

# 3. Locate latest dump and restore
LATEST_BACKUP=$(ls -t /mnt/andromeda/apps/immich/uploads/backups/*.sql.gz | head -n 1)
zcat "$LATEST_BACKUP" | docker exec -i immich_postgres psql -U postgres -d immich

# 4. Restart server
docker start immich_server
```

### Runbook 2: Instant ZFS Snapshot Rollback (Immich or Paperless)
🔴 A rollback discards everything written after the snapshot. Show the production-warning block and get an explicit "yes" first. Docker needs `sudo` on Prime, so the containers are stopped and
started through Portainer (stop **removes** a stack's containers; data and bind mounts stay; start recreates them). Datasets and snapshot names below were verified live (2026-11-28):
`andromeda/apps/immich/db`, `andromeda/apps/paperless/documents`, snapshots `@auto-YYYY-MM-DD_02-00-daily` (plus the temporary `@pre-v3-20261128`, destroyed on or after 2026-12-12).
```bash
T=$(tr -d '[:space:]' < ~/.portainer/prime_token); A=https://192.168.0.100:9443
ssh prime 'export PATH=$PATH:/usr/sbin; zfs list -t snapshot -o name -r andromeda/apps/immich/db | tail -5'   # pick the snapshot, confirm it exists

# Immich DB: stop the stack (stack 9 `immich`: immich_server, immich_postgres, …), roll back, start it again
curl -sk -X POST -H "X-API-Key: $T" "$A/api/stacks/9/stop?endpointId=2"
#   rollback: TrueNAS UI → Datasets → andromeda/apps/immich/db → Snapshots → Rollback  (or, as root: zfs rollback -r andromeda/apps/immich/db@auto-YYYY-MM-DD_02-00-daily)
curl -sk -X POST -H "X-API-Key: $T" "$A/api/stacks/9/start?endpointId=2"

# Paperless documents: stack 62 `paperless-ngx` (paperless-webserver, paperless_valkey, …); dataset andromeda/apps/paperless/documents
curl -sk -X POST -H "X-API-Key: $T" "$A/api/stacks/62/stop?endpointId=2"
#   rollback as above, snapshot @auto-YYYY-MM-DD_02-00-daily
curl -sk -X POST -H "X-API-Key: $T" "$A/api/stacks/62/start?endpointId=2"
```
`zfs rollback` needs root (the owner's `sudo`, or the TrueNAS UI). The rollback step itself has **not been rehearsed**: do it first on a throwaway clone (`zfs clone`) if time allows.

### Runbook 3: Vaultwarden Restore on Prime
🔴 Production data (the only copy of the passwords may be this one). Show the production-warning block and get an explicit "yes" first.
Vaultwarden runs in Portainer stack 74 (`vaultwarden-stack`), data in `/mnt/orion/apps-config/vaultwarden/`. SQLite runs in WAL mode.
```bash
# Best source first: the atomic daily snapshot made by TrueNAS cron job 1 (02:30): db_YYYYMMDD_HHMMSS.sqlite3
ssh prime "ls -la /mnt/orion/apps-config/vaultwarden/ | grep -E 'db_2|db.sqlite3'"
# Verify the candidate BEFORE using it: row count, never just integrity_check (a 0-byte file passes it)
ssh prime "python3 -c \"import sqlite3;c=sqlite3.connect('file:/mnt/orion/apps-config/vaultwarden/db_YYYYMMDD_HHMMSS.sqlite3?mode=ro',uri=True);print(c.execute('select count(*) from ciphers').fetchone())\""
# 1. stop the app (Portainer: POST /api/stacks/74/stop?endpointId=2 — this removes the container, data stays)
# 2. keep the current files: copy db.sqlite3, db.sqlite3-wal, db.sqlite3-shm to a fresh timestamped name
# 3. 🔴 remove ALL THREE live files (db.sqlite3, -wal, -shm) before copying the snapshot in, or SQLite replays the stale WAL over your restore
# 4. copy the snapshot in as db.sqlite3 (prime-put-file.sh, owner 568:568), then start the stack: POST /api/stacks/74/start?endpointId=2
# Off-site fallback: pcloud:Backups/Krynet-Prime/Configs/vaultwarden (and the older pcloud:Backups/Krynet-Agni/vaultwarden)
```

---

## ✅ A backup is a hypothesis until it is restored

Verifying that a backup *exists* is not verifying that it *works*. The only proof is
a restore.

**After any restore runbook above:**

```bash
# service came back
ssh <node> "docker ps --filter name=<container> --format '{{.Names}} {{.Status}}'"

# the data is actually there — count something, do not just check it opens
# (SQLite services: integrity_check plus a row count)
sqlite3 <restored.db> "PRAGMA integrity_check;"
sqlite3 <restored.db> "SELECT COUNT(*) FROM <a busy table>;"
```

**Periodically, without an incident to force it:** restore one service into a
throwaway location and confirm the row counts. Never test a restore by overwriting
the live volume.

### 🔴 SQLite services: the `.db` file alone is not a backup

Any service whose database runs in **WAL mode** keeps recent committed data in a
`-wal` sidecar until a checkpoint. Copying only the `.db` file silently loses it, and
the resulting copy still passes `integrity_check`.

Use a WAL-aware snapshot, from a read-only connection:

```bash
sqlite3 "file:/path/to/service.db?mode=ro" ".backup '/tmp/snapshot.db'"
```

`?mode=ro` matters: a read-write connection may checkpoint on close, writing to a
live database from what looks like a read command.

**Restoring in** has the mirror hazard — a new `.db` beside a stale `-wal`/`-shm`
will be replayed over or refused. Stop the container, remove all three files, copy
in, fix ownership, start, then verify.

---

## 🔴 Both nodes share ONE pCloud token

The `[pcloud]` section's `token =` line was identical in all `rclone.conf` files when last verified by hash (2026-10-05, three files then; Agni's is gone, so now Prime's and Legion's). **When it is revoked, every off-site backup fails** — but each Healthchecks check only goes
`down` at that node's next run, so the fleet looks half broken for up to 12 h.

**Signature** (container log): `pcloud error: Revoked 'access_token' provided, you need to re-authorize
the application`, then `Healthcheck: FAILED`.

**Re-authorize** (owner — OAuth needs a browser, so on the personal Mac):

```bash
rclone authorize "pcloud"    # prints a token JSON — paste it, never commit it
```

Replace the `token =` line in both files, then restart each backup container (its loop runs
immediately on start) and confirm every check turns `up` **and** the log says `Healthcheck: SUCCESS`:

| Node | File | Container |
|---|---|---|
| Legion | `/home/legion/apps/docker/rclone/config/rclone.conf` | `backup-legion` |
| Prime | `/mnt/orion/apps-config/rclone/rclone.conf` (writable by `truenas_admin`) | `backup-prime` — restart via Portainer |

Compare tokens without printing them: `grep '^token' <file> | sha256sum | cut -c1-12`.

## 🔴 Two ways a backup lies (measured on this fleet, 2026-08-30)

**1. `PRAGMA integrity_check` returns `ok` for a 0-byte file.** An empty file is trivially
self-consistent, so the check cannot distinguish "intact" from "empty". A `nucleus.db` pre-deploy
backup was verified at creation (2.6 MB, `ok`, 1607 transactions), then found at **0 bytes** two hours
later — still reporting `ok`.

**Verify by ROW COUNT, against a figure you know:**

```bash
sqlite3 "$BACKUP" "SELECT COUNT(*) FROM transactions;"   # compare with production
sqlite3 "$BACKUP" "SELECT SUM(amount) FROM transactions WHERE type='expense';"
```

**2. `ssh host "cat remote" > local` truncates `local` BEFORE `cat` runs.** That is how the file above
became empty: the line was re-run after the remote temp had been cleaned up, so `cat` failed, the
redirect had already emptied the destination, and the shell exited **0**. A silent, successful-looking
destruction of the only copy.

```bash
# Refuse rather than overwrite. Timestamped names make collisions impossible anyway.
DEST=~/Downloads/nucleus-pre-$(date -u +%Y%m%dT%H%M%SZ).db
[ -e "$DEST" ] && { echo "REFUSING: $DEST exists"; exit 1; }
```

**And re-verify immediately before you rely on it**, not only when it was taken. A backup that was
good an hour ago is a hypothesis about now.
