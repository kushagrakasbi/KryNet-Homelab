#!/usr/bin/env python3
"""Validate the repo's docs and skills. Read-only. Exit 0 = clean, 1 = findings.

Checks (everything under the repo root, skipping .git, Archive/ and archive/ directories):
  1. Every skill under .agents/skills/<name>/SKILL.md has valid YAML-ish frontmatter with `name` (== its directory) and a non-empty `description`.
  2. Every relative markdown link [text](target) resolves to an existing file or directory (http(s)/mailto/#anchor targets are skipped).
  3. Every backticked repo path in a skill or top-level doc (scripts/…, stacks/…, config/…, docs/…, .agents/…) exists. Paths containing <, >, *, {, $, or
     placeholders, and paths inside fenced code blocks that are clearly examples, are skipped.
Usage: scripts/check-docs.py [--root DIR] [--quiet]
"""
import os, re, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if "--root" in sys.argv:                      # validate another checkout, e.g. the public mirror
    ROOT = os.path.abspath(sys.argv[sys.argv.index("--root") + 1])
SKIP_DIRS = {".git", "Archive", "archive", "node_modules", ".claude"}
LINK = re.compile(r"(?<!\!)\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
TICK = re.compile(r"`((?:scripts|stacks|config|docs|\.agents)/[A-Za-z0-9_./@+-]+)`")
find = []

def md_files():
    for dp, dn, fn in os.walk(ROOT):
        dn[:] = [d for d in dn if d not in SKIP_DIRS]
        for f in fn:
            if f.endswith(".md"):
                yield os.path.join(dp, f)

def rel(p): return os.path.relpath(p, ROOT)

# 1. skills frontmatter
sk = os.path.join(ROOT, ".agents", "skills")
for name in (sorted(os.listdir(sk)) if os.path.isdir(sk) else []):   # the public mirror ships no skills
    f = os.path.join(sk, name, "SKILL.md")
    if not os.path.isfile(f):
        find.append(f"skill {name}: SKILL.md missing"); continue
    t = open(f, encoding="utf-8").read()
    m = re.match(r"---\n(.*?)\n---\n", t, re.S)
    if not m:
        find.append(f"skill {name}: no frontmatter"); continue
    fm = m.group(1)
    n = re.search(r"(?m)^name:\s*(\S+)\s*$", fm)
    d = re.search(r"(?ms)^description:\s*(?:>-?|\|-?)?\s*\n?(.+?)(?=^\w+:|\Z)", fm)
    if not n or n.group(1) != name: find.append(f"skill {name}: frontmatter name is {n.group(1) if n else None!r}, expected {name!r}")
    if not d or len(d.group(1).strip()) < 20: find.append(f"skill {name}: description missing or too short")

# 2 + 3. links and backticked paths
paths_mode = "--paths" in sys.argv or True
for f in md_files():
    text = open(f, encoding="utf-8", errors="replace").read()
    base = os.path.dirname(f)
    # links (skip fenced code blocks so shell snippets with [ ] ( ) are not misread)
    prose = re.sub(r"```.*?```", "", text, flags=re.S)
    for tgt in LINK.findall(prose):
        if re.match(r"^(https?:|mailto:|#|tel:)", tgt): continue
        t = tgt.split("#")[0]
        if not t: continue
        if not os.path.exists(os.path.normpath(os.path.join(base, t))):
            find.append(f"{rel(f)}: broken link -> {tgt}")
    # backticked repo paths: only for skills and top-level/handoff/docs index files, outside code fences
    if f.startswith(os.path.join(ROOT, ".agents")) or os.path.dirname(f) == ROOT or "/docs/handoff/" in f:
        for p in TICK.findall(prose):
            if re.search(r"[<>*{}$]|YYYY|HHMM|XXXX|\.\.\.|<", p): continue
            p = p.rstrip(".,:;)")
            top = p.split("/")[0]; second = p.split("/")[1] if "/" in p else ""
            if top == "config" and not os.path.isdir(os.path.join(ROOT, "config", second)): continue   # e.g. HA websocket type config/entity_registry/update
            if not os.path.exists(os.path.join(ROOT, p)):
                find.append(f"{rel(f)}: path not found -> {p}")

if "--quiet" not in sys.argv:
    for x in sorted(set(find)): print("FAIL", x)
print(f"checked {len(list(md_files()))} markdown files, {len(os.listdir(sk)) if os.path.isdir(sk) else 0} skills: {len(set(find))} finding(s)")
sys.exit(1 if find else 0)
