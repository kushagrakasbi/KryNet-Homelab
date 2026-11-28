#!/usr/bin/env bash
# Mirror every committed skill (.agents/skills/<name>) into .claude/skills/, where Claude Code
# discovers skills. The mirror is local scaffolding, git-excluded, so a fresh clone — or a new
# skill merged from another machine — is invisible to Claude until this runs. Idempotent.
#
# Usage:  scripts/link-skills.sh        (run from anywhere inside the repo)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
mkdir -p .claude/skills

# Keep the mirror out of git, as AGENTS.md requires.
grep -qxF '.claude/' .git/info/exclude 2>/dev/null || echo '.claude/' >> .git/info/exclude

made=0; kept=0
for d in .agents/skills/*/; do
    name="$(basename "$d")"
    link=".claude/skills/$name"; target="../../.agents/skills/$name"
    if [ -L "$link" ] && [ "$(readlink "$link")" = "$target" ]; then kept=$((kept+1)); continue; fi
    [ -e "$link" ] && [ ! -L "$link" ] && { echo "SKIP  $link exists and is not a symlink — left alone"; continue; }
    ln -sfn "$target" "$link"; echo "link  $link -> $target"; made=$((made+1))
done

# A skill deleted upstream leaves a dangling link; remove only links that point into .agents/skills.
for l in .claude/skills/*; do
    [ -L "$l" ] || continue
    case "$(readlink "$l")" in ../../.agents/skills/*) [ -e "$l" ] || { rm "$l"; echo "prune $l (target gone)"; } ;; esac
done

echo "skills linked: $made new, $kept already in place"
