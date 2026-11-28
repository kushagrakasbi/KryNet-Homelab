@AGENTS.md

# Claude Code notes for this repo

`AGENTS.md` (imported above) is the **single source of truth** for fleet rules; do not duplicate its content here. This file only adds what is specific to Claude Code.

- **Start of every session:** `scripts/fleet-validate.sh` (read-only, ~10 s; exit 0 = healthy) and compare it with `docs/handoff/HANDOFF.md` §2. If they disagree, fix the doc first.
- **Skills** live in `.agents/skills/<name>/` (committed). Claude Code only discovers `.claude/skills/`, which is a git-excluded symlink mirror: run `scripts/link-skills.sh` after cloning and **after any merge that adds a skill** (idempotent; it prints `skills linked: N new, M already in place`).
- **State of the work** is in `docs/handoff/` (`HANDOFF.md` → `TRAPS.md` → `PLAN.md`). Update `HANDOFF.md` and `PROGRESS.md` at every milestone and before you stop (the `session-handoff` skill).
- **Never print, log or commit secrets.** Read tokens into variables from `~/.portainer/prime_token`, `~/.ha/token` and similar; never `source` env files; never use `set -x` around them; mask values when you echo diffs of config files.
- **Production fleet, no staging.** Anything destructive needs the production-warning block in `AGENTS.md` and an explicit "yes". Docker on Prime needs `sudo`: use `scripts/prime-exec.sh` and `scripts/prime-put-file.sh` (Portainer API), never ask for a Prime sudo password.
- **Git:** one new branch per task from an up-to-date `main`; Conventional Commits for commits and PR titles; before pushing to any existing branch run `gh pr list --head <branch> --state all` (a merged branch must not be reused). Do not merge PRs yourself.
- **A merged PR deploys nothing** (stacks are not git-backed). Report "merged", not "deployed", and verify with `scripts/drift-check.sh`.
