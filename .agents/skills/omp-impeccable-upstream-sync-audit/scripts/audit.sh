#!/usr/bin/env bash
# Prints what changed upstream between two Impeccable CLI releases in the parts omp-impeccable mirrors or overrides.
# Usage: audit.sh <old cli tag, e.g. cli-v4.11.1> [<new cli tag; default the newest>]
# Env: IMPECCABLE_CLONE, a clone of pbakaus/impeccable whose `origin` is upstream. Without it the script keeps a
# partial clone (blobs under 1 MB) in ${XDG_CACHE_HOME:-~/.cache}/omp-impeccable/impeccable.
set -eu
old=${1:?usage: audit.sh <old cli tag> [<new cli tag>]}
plugin=$(cd "$(dirname "$0")/../../../.." && pwd)
clone=${IMPECCABLE_CLONE:-${XDG_CACHE_HOME:-$HOME/.cache}/omp-impeccable/impeccable}
[ -d "$clone/.git" ] || git clone -q --filter=blob:limit=1m --no-checkout https://github.com/pbakaus/impeccable.git "$clone"
cd "$clone"
git fetch -q origin --tags
new=${2:-$(git tag -l 'cli-v*' --sort=-v:refname | head -1)}
ov=${old#cli-v} nv=${new#cli-v}
section() { printf '\n## %s\n' "$1"; }
# Versions of existing <prefix>* tags after $ov, up to and including $nv.
between() {
  { printf '%s\n' "$ov" "$nv"; git tag -l "$1*" | sed "s/^$1//"; } | sort -uV |
    awk -v o="$ov" -v n="$nv" '$0 == o { on = 1; next } on { print } $0 == n { exit }' |
    while read -r v; do git rev-parse -q --verify "refs/tags/$1$v" >/dev/null && echo "$v"; done
}

echo "# $old..$new"

section "CLI release notes"
for v in $(between cli-v); do
  printf '\n### cli-v%s\n' "$v"
  gh release view "cli-v$v" -R pbakaus/impeccable --json body -q .body
done

section "Skill releases (install downloads the newest stable one; a prerelease is served only on the beta channel)"
for v in $(between skill-v); do
  pre=$(gh release view "skill-v$v" -R pbakaus/impeccable --json isPrerelease -q .isPrerelease)
  printf 'skill-v%s  engine %s  prerelease=%s\n' "$v" "$(git show "skill-v$v:.omp/skills/impeccable/scripts/VERSION")" "$pre"
done

section "Paths the plugin mirrors"
git diff --stat=120 "$old" "$new" -- .omp/skills/impeccable/SKILL.md .omp/skills/impeccable/reference/live.md \
  .omp/skills/impeccable/reference/hooks.md .omp/skills/impeccable/reference/doctor.md .omp/skills/impeccable/scripts/impeccable \
  .claude/agents skill/agents docs/HARNESSES.md scripts/lib/transformers/providers.js skill/hermes-plugin \
  crates/hook/src crates/live/src/live_poll.rs crates/live/src/instructions.rs crates/live/src/browser_open.rs \
  crates/context/src/context_cli.rs crates/skills/src/commands.rs | cat

section "Commands and utilities in the OMP skill (- old, + new): table rows, route labels, the Utilities line's commands"
# shellcheck disable=SC2016 # the backticks are Markdown, not command substitution
table() {
  git show "$1:.omp/skills/impeccable/SKILL.md" | grep -oE '^\| `[a-z-]+|^\*\*[A-Za-z /]+:\*\*|^[A-Z][a-z]+: ' || true
  git show "$1:.omp/skills/impeccable/SKILL.md" | grep -E '^Utilities: ' | grep -oE '`[a-z-]+`' | sed 's/^/Utilities /' || true
}
diff <(table "$old") <(table "$new") || true

section "Reference files (- old, + new): a removed one may be a command the plugin still lists"
refs() { git ls-tree --name-only "$1" .omp/skills/impeccable/reference/ | sed 's|.*/||'; }
diff <(refs "$old") <(refs "$new") || true

section "Live events that need an agent reply (- plugin agentReplyEvents, + upstream)"
diff <(sed -n '/^const agentReplyEvents/,/]);/p' "$plugin/extensions/impeccable.ts" | grep -o "'[a-z_]*'" | tr -d "'" | sort) \
  <(git show "$new:crates/live/src/live_poll.rs" | sed -n '/EVENT_TYPES_NEEDING_AGENT_REPLY: /,/];/p' | grep -o '"[a-z_]*"' | tr -d '"' | sort) &&
  echo "same"

section "Upstream text the plugin matches or overrides (missing means renamed)"
for text in 'MANUAL_DETECTOR_REQUIRED:' 'No design harness is wired' 'not wired in any harness' 'UPDATE_AVAILABLE: ' 'UPDATE_REQUIRED_FOR_WORLD_BUILDER: ' \
  'QUESTION URL: ' 'COMPONENT REVIEW: ' 'IMPECCABLE_QUESTION_FORCE' 'IMPECCABLE_SESSION_ID' 'stop_hook_active' \
  'hookSpecificOutput' 'Following the beta channel' 'EVENT_TYPES_NEEDING_AGENT_REPLY'; do
  git grep -q -F "$text" "$new" -- crates || echo "MISSING: $text"
done
echo "checked"

section "Files reading CI (- $old, + $new): each new one may misbehave in OMP's CI=true shells"
ci() { git grep -c -E '"CI"' "$1" -- crates ':!**/tests/**' ':!**/tests.rs' | sed "s/^$1://" | sort; }
diff <(ci "$old") <(ci "$new") || true

section "Files naming OMP (- $old, + $new)"
omp() { git grep -l -i -E '\bomp\b|oh-my-pi' "$1" -- crates scripts docs skill | sed "s/^$1://" | sort; }
diff <(omp "$old") <(omp "$new") || true

section "Hook and live commits"
git log --no-merges --format='%h %ad %s' --date=short "$old..$new" -- crates/hook/src crates/live/src/live_poll.rs \
  crates/live/src/instructions.rs crates/live/src/live_server.rs | cat
