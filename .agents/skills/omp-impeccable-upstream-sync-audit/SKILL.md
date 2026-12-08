---
name: omp-impeccable-upstream-sync-audit
description: "Use to update from upstream Impeccable: sync omp-impeccable, the impeccable-fork engine and the project's vendored skill to a new release, or audit the plugin against upstream features."
---

# Impeccable upstream sync

One sync moves three repos together:

| Repo | What changes |
|---|---|
| `~/src/omp-impeccable` (`Sylonin/omp-impeccable`, linked into omp with `omp plugin link`) | `impeccable` dependency, `extensions/`, tests, README, CHANGELOG `## Unreleased`, this skill |
| `~/src/impeccable-fork` (`origin` = `pbakaus/impeccable`, `fork` = `Sylonin/impeccable`) | branch `project`: the user's engine patches, rebased onto the new `cli-v` tag |
| `~/src/project` | `.omp/skills/impeccable` (skill, engine, `patches/`), `.omp/agents`, and `AGENTS.md` (Environment, Impeccable) |

The old version is the `impeccable` range in `package.json` and `version:` in the project's `.omp/skills/impeccable/SKILL.md`. Scripts, run from any directory:

- `scripts/audit.sh <old cli tag> [<new cli tag>]` fetches upstream tags and prints release notes, skill releases with their engines and prerelease state, the diff of mirrored paths, the command-table change, live reply events against the plugin's `agentReplyEvents`, upstream strings the plugin matches, new `"CI"` readers, new OMP mentions, and hook and live commits.
- `scripts/engine.sh [cargo args]` syncs the fork to build-host and runs `~/impeccable-fork/build.sh` there. Without arguments it builds the release engine and copies it to `/tmp/impeccable-engine-<version>/impeccable`; `engine.sh test -p <crate> [--test <name>]` runs tests.
- `scripts/vendor-project.sh <engine>` builds the fork's skill text with bun, then writes skill, engine, converted agents and `format-patch` output into project.

Run pnpm through a corepack shim: `mkdir -p /tmp/pnpm-shim && corepack enable --install-directory /tmp/pnpm-shim pnpm`, then `PATH=/tmp/pnpm-shim:$PATH pnpm <cmd>`. Commit only when the user asks: conventional commits per repo, CHANGELOG updated with each, no PR to jenkei. Ask before pushing the fork's rewritten `project` branch.

## 1. Audit upstream
Run `audit.sh`, then read what it points at:
- Release notes are on GitHub releases (`cli-v*`); the npm version is the `cli-v` tag. `install` downloads the newest stable `skill-v*` bundle from `impeccable.style/api/download/bundle/universal`; a new one starts as a GitHub prerelease, served only with `--channel=beta`. So npm `latest` can be ahead of what installs (4.13: npm 4.13.4, stable skill 4.13.2 with engine 0.1.36, skill 4.13.4 with engine 0.1.38 a prerelease). Note which engine first ships each hook or live change; the plugin must work with both.
- Upstream's own `omp` provider (4.6+) installs the skill only. If `docs/HARNESSES.md` or the `omp` entry in `scripts/lib/transformers/providers.js` ever gains OMP hooks, subagents or a background live loop, decide whether this plugin is still needed.
- Upstream PR #1905 (open on 7 December 2026, fixes #1888) changes the `omp` and `pi` command prefix to `/skill:` (`command_prefix` in `scripts/lib/utils.js` and in `crates/context/src/provider.rs`). Once it ships, the built skill text and the engine output of `foundations`, `design-lookup`, `design-compact`, `world` and `pin` name `/skill:impeccable <verb>`, and `~/.omp/agent/skills` counts as the `omp` provider. `/skill:impeccable` is OMP's own skill command: it loads the skill without this plugin, so none of the plugin's `/impeccable` handling runs (no background live poll, no install, update, pin or hooks, no routing). Decide then between rewriting the prefix in the staged skill before it is copied and routing `/skill:impeccable` input through the `/impeccable` handler; engine output will still say `/skill:`. The plugin's own matching is unaffected: its regexes match launcher commands (`impeccable build-phase`, `context`, `serve-question`), and its `/impeccable pin` writes `.omp/commands/<cmd>.md` without calling upstream's `pin`. Check `gh pr view 1905 -R pbakaus/impeccable`, then `grep -rc '/skill:impeccable' .omp/skills/impeccable` in the stage.
- Skill text (`.omp/skills/impeccable/SKILL.md`): the command table feeds `agentCommands` and `fallbackAgentCommandDescriptions` in `extensions/ui-helpers.ts`; completions read `scripts/command-metadata.json`. 4.13 folded the bold Pin, Hooks, Doctor and Foundations lines into one `Utilities:` line.
- Live: `EVENT_TYPES_NEEDING_AGENT_REPLY` (`crates/live/src/live_poll.rs`) must equal `agentReplyEvents`. Check the `live-complete` and `live-poll --reply` flags and the boot command and output fields in `reference/live.md` `## Start` (`live --allow-missing-context --dev-url --auto-config [--target <path>]`, from `boot_instructions` in `crates/live/src/instructions.rs`). The background poll runs `live-poll --json`: the accept upload is capped at two seconds and its page arrives as `savedTo`. Agent-turn limits in `live.md` (pause after three timeouts) do not bind the background poll; `timeout` events never reach the agent. Since 4.13 Apply refuses unless an agent polled within 60 s (`chat_agent_likely_active`); the background poll counts.
- Hook: `crates/hook/src/hook.rs`, `hook_lib.rs` (`resolve_harness`, `payload()`, the `stop_hook_active` guard), `hook_sessions.rs`, `build_completion.rs`. Plugin events resolve to the `claude` harness. From engine 0.1.38, Stop scans only the files PostToolUse recorded under the same `session_id` (`~/.impeccable/hook-sessions/<sha>`) and reports each finding once per session; the shell-write discovery (`stop_discovery.rs`, dated by a UUIDv7 id or `transcript_path`) is gone. A `SessionStart` event would run Claude's branch: `CLAUDE_ENV_FILE` identity and account-only How we build lines. `MANUAL_DETECTOR_REQUIRED` comes from `automatic_hook_mode` and `current_hook_wiring` in `crates/context/src/context_cli.rs` (a recent `.impeccable/hook.cache.json` counts as wiring for manifest providers, not `omp`); the "not wired" lines from `crates/hook/src/admin.rs`. The Hermes plugin (`skill/hermes-plugin/__init__.py`) is the closest analogue to this plugin's hook.
- `impeccable update` (`crates/skills/src/commands.rs` `update`): `/impeccable update` mirrors what it prints after `Done!` (the doctor report) and passes `--channel`.
- Account and Loop work (`crates/account`, `crates/cli/src/loop_connect.rs`, `designer.rs`, `agent_lines.rs`) has no OMP surface; check it only for new `CI` readers.

## 2. Update the plugin
- `pnpm add impeccable@^<new>`; it adds a `minimumReleaseAgeExclude` entry for a release under a day old.
- Stage a real install and check it:
  ```sh
  rm -rf /tmp/stage && mkdir -p /tmp/stage/.git && cd /tmp/stage
  node ~/src/omp-impeccable/node_modules/impeccable/cli/bin/cli.js install --providers=omp,claude-code --scope=project -y --no-hooks --force
  grep -rlE '\.(agents|pi|claude)/skills/impeccable' --include=*.md .omp   # must print nothing
  ```
  `Download failed: invalid zip data` means a 3.x CLI; `Unknown provider(s): omp` means one before 4.6. Check `scripts/impeccable --help` for renamed verbs, and that `.claude/agents/*.md` still converts: OMP ignores `effort` (becomes `thinkingLevel`), reads `model: inherit` as a model name (dropped), and has only a `tools` allowlist (`parseAgentFields` in `pi-coding-agent/src/discovery/helpers.ts`), so `disallowedTools` becomes an allowlist.
- Probe the hook in `/tmp/stage` with an `index.html` holding gradient text and low-contrast colours, and a scratch `HOME`:
  ```sh
  printf '{"hook_event_name":"PostToolUse","session_id":"%s","cwd":"%s","tool_name":"Write","tool_input":{"file_path":"%s/index.html"}}' "$S" "$PWD" "$PWD" | .omp/skills/impeccable/scripts/impeccable hook
  ```
  It needs `.impeccable/config.local.json` with `{"hook":{"consent":"accepted"}}`. Then send Stop with the same `session_id` and `stop_hook_active` false, then true.
- Probe `context` with a scratch `HOME`, with `CI=true` and without: only the run without `CI` prints `TELEMETRY_NOTICE` and records `"telemetry": true`.
- Change the extension, cover new behaviour in `test/extension.test.ts`, and mutation-check each new guard (remove it, see the test fail, restore it). Run `PATH=/tmp/pnpm-shim:$PATH pnpm release:check`.
- Update CHANGELOG `## Unreleased`, the README's "As of 4.x" line and comparison table, and this skill.

## 3. Rebase the engine patches
```sh
cd ~/src/impeccable-fork
git fetch origin --tags
git branch project-<old> project
git checkout -B project cli-v<new>
git cherry-pick cli-v<old>..project-<old>
```
- Drop a patch upstream accepted. Oracle goldens that conflict take upstream's side (`git checkout --ours <golden>`) and are re-recorded below.
- `scripts/engine.sh` builds the release engine (4 to 9 minutes after a tag change). Then test the crates the patches touch (`git diff --stat cli-v<new> project`), for example `engine.sh test -p impeccable-comp-verbs -p impeccable-context`, `engine.sh test -p impeccable-browser --test html_snapshot`, `engine.sh test -p impeccable --test capture_snapshot --test component_capture --test entry_capture`.
- Replay upstream's corpus locally (about 3 minutes); the designer cases need `lsof`:
  ```sh
  nix shell nixpkgs#lsof -c sh -c 'IMPECCABLE_BIN=/tmp/impeccable-engine-<v>/impeccable node tests/oracle/run.mjs'
  ```
  To tell patch effects from the environment, replay the official engine too (`node_modules/@impeccable/cli-linux-x64/bin/impeccable` after `bun install` in the fork) and compare the failing cases. A failure the patches cause is re-recorded with `nix shell nixpkgs#lsof -c node tests/oracle/record.mjs --bin=<engine> <case id>`; check the golden differs only by the patch (the doctor known keys gain `fingerprintScope` and `webRoot`), then amend it into the patch that causes it (`git commit --fixup` and `git rebase -i --autosquash cli-v<new>`). Rerun until `0 fail`.

## 4. Vendor into project
- `scripts/vendor-project.sh /tmp/impeccable-engine-<v>/impeccable`. It refuses an engine whose version differs from the skill's `scripts/VERSION`.
- Update the project's `AGENTS.md` (Environment, Impeccable): release, tag and date, engine version, and the patch list.

## 5. Verify in real omp
- E2E in print mode, with a scratch `HOME` that symlinks `~/.omp`, `~/.impeccable/bin` and `~/.gitconfig`, in a copy of `/tmp/stage`, and with `env -u CI` (your own shell has `CI=true`, which the plugin's process would inherit): `omp -p "Run .omp/skills/impeccable/scripts/impeccable context ..."`.
- Discovered agents: `omp -p "Without calling tools, list task agents starting with impeccable"`.
- TUI in tmux: `tmux new-session -d -s imp -x 200 -y 50 -c <project>`, then `send-keys 'omp' Enter` (as the session command omp exits at once). Export `IMPECCABLE_BROWSER=<recorder script>` first, or `/impeccable live` opens the user's browser. Send text with `send-keys -l`, then `Escape` (closes autocomplete), then `Enter`. Test a free-form prompt, `/impeccable live status` and `/impeccable live --delivery=aside`. A plain `index.html` without CSP is enough for Live.
- Live events without a browser: read `port` and `token` from `.impeccable/live/server.json` and `curl -X POST http://localhost:<port>/events` with `{token, type, id, ...}`. Post a `steer` first (`id` 8 hex chars, `message`, `pageUrl`), then e.g. `variant_mount_failed` (`variant`, `url`, `error`) on the same id; the agent answers through `impeccable_live_reply` and the poll resumes.
- Pinned commands registered mid-session show in autocomplete only after an omp restart.

## Pitfalls
- pnpm 11.8's lockfile verifier ignores `minimumReleaseAgeExclude`: within a day of an upstream release `release:check` fails with `ERR_PNPM_MINIMUM_RELEASE_AGE_VIOLATION`. Prefix that run with `pnpm_config_minimum_release_age=0`.
- OMP sets `CI=true` in every agent shell (`NON_INTERACTIVE_ENV` in `pi-coding-agent/src/exec/non-interactive-env.ts`; `PI_BASH_NO_CI=1` drops it). Decision pages have an override (`IMPECCABLE_QUESTION_FORCE`), account syncs have none, and `context`'s one-time `TELEMETRY_NOTICE` (`notice_directive` in `crates/context/src/telemetry.rs`, 4.12+) has none, so the plugin reruns `context` from its own environment until `~/.impeccable/config.json` holds a `telemetry` choice.
- Unit fixtures fake `scripts/impeccable` as a sh dispatcher to `scripts/verbs/<verb>.mjs`; real behaviour shows only in the staged install. `process.versions.bun` is unset under vitest, so the `BUN_BE_BUN` spawn path runs only in real omp.
- A `tool_call` input revision is persisted as the model's own command, and the model may rerun the call to undo it: pair every revision with `additionalContext` and match commands narrowly. OMP exports `PI_SESSION_ID`, but the engine reads only `IMPECCABLE_SESSION_ID` or `CODEX_THREAD_ID`.
- The oracle normalizes `'<path>/impeccable' hooks` to `<HOOK_ADMIN_CMD>` only when the binary is named `impeccable`; under another name about 37 hook cases fail.
- `engine.sh` syncs by content without source mtimes, so cargo rebuilds what changed. A sync that keeps mtimes (`rsync -a`) can leave a changed source older than the last build, and cargo skips it.
