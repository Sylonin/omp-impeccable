#!/bin/sh
# Vendors the fork's branch `project` into ~/src/project: upstream's OMP skill text built from the fork,
# the shipped subagents converted by this plugin's ompAgent, the given engine, and the patches over the cli-v tag.
# Usage: vendor-project.sh <engine binary built from that branch, e.g. /tmp/impeccable-engine-0.1.38>
# Env: IMPECCABLE_FORK (default ~/src/impeccable-fork), PROJECT (default ~/src/project).
set -eu
engine=$(realpath "${1:?usage: vendor-project.sh <engine binary>}")
fork=${IMPECCABLE_FORK:-$HOME/src/impeccable-fork}
theo=${PROJECT:-$HOME/src/project}
plugin=$(cd "$(dirname "$0")/../../../.." && pwd)
skill=$theo/.omp/skills/impeccable

[ "$(git -C "$fork" branch --show-current)" = project ] || { echo "check out branch project in $fork" >&2; exit 1; }
[ -z "$(git -C "$fork" status --porcelain --untracked-files=no)" ] || { echo "$fork has uncommitted changes" >&2; exit 1; }
base=$(git -C "$fork" describe --tags --abbrev=0 --match 'cli-v*' HEAD)

(cd "$fork" && bun install --frozen-lockfile >/dev/null && bun run scripts/build.js --skip-root-sync >/dev/null)
built=$fork/dist/omp/.omp/skills/impeccable

# The launcher runs the sibling engine only when it reports the version the skill pins.
pinned=$(cat "$built/scripts/VERSION")
probe=$(IMPECCABLE_LAUNCHER_PROBE=1 "$engine" engine-probe)
[ "$probe" = "impeccable-engine $pinned" ] || { echo "$engine reports '$probe', the skill pins $pinned" >&2; exit 1; }

rsync -a --delete --exclude=/scripts/bin --exclude=/patches "$built/" "$skill/"
install -D -m 755 "$engine" "$skill/scripts/bin/linux-x64/impeccable"

rm -f "$skill"/patches/*.patch
git -C "$fork" format-patch -q -o "$skill/patches" "$base..HEAD"

# As /impeccable install does: drop the agents omp-impeccable wrote, then convert the Claude Code build's.
grep -l '^managed-by: omp-impeccable$' "$theo"/.omp/agents/*.md 2>/dev/null | xargs -r rm --
(cd "$plugin" && bun -e '
  import { readdirSync, readFileSync, writeFileSync } from "node:fs";
  import { ompAgent } from "./extensions/impeccable.ts";
  const [src, dest] = process.argv.slice(1);
  for (const f of readdirSync(src).filter((f) => f.endsWith(".md")))
    writeFileSync(`${dest}/${f}`, ompAgent(readFileSync(`${src}/${f}`, "utf8")));
' "$fork/dist/claude-code/.claude/agents" "$theo/.omp/agents")

echo "Vendored $base (skill $(sed -n 's/^version: //p' "$skill/SKILL.md"), engine $pinned) with $(ls "$skill/patches" | wc -l) patches:"
git -C "$theo" status --short -- .omp
