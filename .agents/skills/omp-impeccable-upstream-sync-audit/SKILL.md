---
name: omp-impeccable-upstream-sync-audit
description: "Use to update omp-impeccable to a new upstream Impeccable release, audit the plugin against upstream features, or check a project that runs a patched engine from a fork's releases."
---

# Impeccable upstream sync

A sync changes this repo: the `impeccable` dependency, `extensions/`, tests, the README, CHANGELOG `## Unreleased` and this skill. The old version is the `impeccable` range in `package.json`.

`scripts/audit.sh <old cli tag> [<new cli tag>]` (run from any directory) prints release notes, skill releases with their engines and prerelease state, the diff of mirrored paths, the command-table and reference-file changes, live reply events against the plugin's `agentReplyEvents`, upstream strings the plugin matches, new `"CI"` readers, new OMP mentions, and hook and live commits. It reads a clone of `pbakaus/impeccable` at `IMPECCABLE_CLONE`, or keeps its own under `~/.cache/omp-impeccable/`.

Run pnpm through a corepack shim: `mkdir -p /tmp/pnpm-shim && corepack enable --install-directory /tmp/pnpm-shim pnpm`, then `PATH=/tmp/pnpm-shim:$PATH pnpm <cmd>`. Commit only when the user asks: conventional commits, with the CHANGELOG updated in each.

## 1. Audit upstream
Run `audit.sh`, then read what it points at:
- Release notes are on GitHub releases (`cli-v*`); the npm version is the `cli-v` tag. `install` downloads the newest stable `skill-v*` bundle from `impeccable.style/api/download/bundle/universal`; a new one starts as a GitHub prerelease, served only with `--channel=beta`. So npm `latest` can be ahead of what installs (4.13: npm 4.13.4, stable skill 4.13.2 with engine 0.1.36, skill 4.13.4 with engine 0.1.38 a prerelease). Note which engine first ships each hook or live change; the plugin must work with both.
- Upstream's own `omp` provider (4.6+) installs the skill only. If `docs/HARNESSES.md` or the `omp` entry in `scripts/lib/transformers/providers.js` ever gains OMP hooks, subagents or a background live loop, decide whether this plugin is still needed.
- Upstream PR #1905 (open on 7 December 2026, fixes #1888) changes the `omp` and `pi` command prefix to `/skill:` (`command_prefix` in `scripts/lib/utils.js` and in `crates/context/src/provider.rs`). Once it ships, the built skill text and the engine output of `design-lookup`, `design-compact`, `world` and `pin` name `/skill:impeccable <verb>`, and `~/.omp/agent/skills` counts as the `omp` provider. `/skill:impeccable` is OMP's own skill command: it loads the skill without this plugin, so none of the plugin's `/impeccable` handling runs (no background live poll, no install, update, pin or hooks, no routing). Decide then between rewriting the prefix in the staged skill before it is copied and routing `/skill:impeccable` input through the `/impeccable` handler; engine output will still say `/skill:`. The plugin's own matching is unaffected: its regexes match launcher commands (`impeccable build-phase`, `context`, `serve-question`), and its `/impeccable pin` writes `.omp/commands/<cmd>.md` without calling upstream's `pin`. Check `gh pr view 1905 -R pbakaus/impeccable`, then `grep -rc '/skill:impeccable' .omp/skills/impeccable` in the stage.
- Skill text (`.omp/skills/impeccable/SKILL.md`): the command table and the `Utilities:` line feed `agentCommands` and `fallbackAgentCommandDescriptions` in `extensions/ui-helpers.ts`; completions read `scripts/command-metadata.json`. 4.13 folded the bold Pin, Hooks, Doctor and Foundations lines into one `Utilities:` line, and 4.13.6 dropped `foundations` (its reference file and its engine command) while stable 4.13.2 still has it, so a listed command must follow the installed skill.
- Live: `EVENT_TYPES_NEEDING_AGENT_REPLY` (`crates/live/src/live_poll.rs`) must equal `agentReplyEvents`. Check the `live-complete` and `live-poll --reply` flags and the boot command and output fields in `reference/live.md` `## Start` (`live --allow-missing-context --dev-url --auto-config [--target <path>]`, from `boot_instructions` in `crates/live/src/instructions.rs`). The background poll runs `live-poll --json`: the accept upload is capped at two seconds and its page arrives as `savedTo`. Agent-turn limits in `live.md` (pause after three timeouts) do not bind the background poll; `timeout` events never reach the agent. Since 4.13 Apply refuses unless an agent polled within 60 s (`chat_agent_likely_active`); the background poll counts.
- Hook: `crates/hook/src/hook.rs`, `hook_lib.rs` (`resolve_harness`, `payload()`, the `stop_hook_active` guard), `hook_sessions.rs`, `build_completion.rs`, `edit_scope.rs`. Plugin events resolve to the `claude` harness. From engine 0.1.38, Stop scans only the files PostToolUse recorded under the same `session_id` (`~/.impeccable/hook-sessions/<sha>`) and reports each finding once per session; the shell-write discovery (`stop_discovery.rs`, dated by a UUIDv7 id or `transcript_path`) is gone. From engine 0.1.40 a clean edit prints nothing, and PostToolUse reports only the findings an edit introduced when it gets the file's text from before the edit (Claude's `tool_response` with `originalFile`, Edit's `oldString` and `newString`, an `apply_patch` command, or `tool_input` old and new strings); without it every finding in the file is reported and no Stop baseline forms. The plugin sends Claude's Write response (`type`, `content`, `originalFile`): the edit tool's `oldText` per file, or the file as read at a write call's `tool_call`. A `SessionStart` event would run Claude's branch: `CLAUDE_ENV_FILE` identity and account-only How we build lines. `MANUAL_DETECTOR_REQUIRED` comes from `automatic_hook_mode` and `current_hook_wiring` in `crates/context/src/context_cli.rs` (a recent `.impeccable/hook.cache.json` counts as wiring for manifest providers, not `omp`); the "not wired" lines from `crates/hook/src/admin.rs`. The Hermes plugin (`skill/hermes-plugin/__init__.py`) is the closest analogue to this plugin's hook.
- `impeccable update` (`crates/skills/src/commands.rs` `update`): `/impeccable update` mirrors what it prints after `Done!` (the doctor report) and passes `--channel`.
- Account and Loop work (`crates/account`, `crates/cli/src/loop_connect.rs`, `designer.rs`, `agent_lines.rs`) has no OMP surface; check it only for new `CI` readers.

## 2. Update the plugin
- `pnpm add impeccable@^<new>`; it adds a `minimumReleaseAgeExclude` entry for a release under a day old.
- Stage a real install and check it, from this repo's root:
  ```sh
  cli=$PWD/node_modules/impeccable/cli/bin/cli.js
  rm -rf /tmp/stage && mkdir -p /tmp/stage/.git && cd /tmp/stage
  node "$cli" install --providers=omp,claude-code --scope=project -y --no-hooks --force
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

## 3. Patched engines
A project with `.omp/skills/impeccable/patches/fork.json` (`{"repo": "<owner>/<name>"}`) runs an engine that a fork of Impeccable builds with patches. `/impeccable install` and `update` there install the stock skill for the channel, then put in the engine from the fork's release `patched-v<version>-<n>` (the highest `n`): asset `impeccable-<os>-<arch>`, checked against its `.sha256` and its `engine-probe` against the skill's `scripts/VERSION`, plus the release's `*.patch` files. With no such release the project stays as it is. The fork's README says how its workflow builds a release and what to do when the patches stop applying.

To check the flow against a real fork release, run `/impeccable update` in a copy of such a project, then `.omp/skills/impeccable/scripts/impeccable doctor` there, and `diff` its `patches/` with the release's patch assets.

## 4. Verify in real omp
- E2E in print mode, with a scratch `HOME` that symlinks `~/.omp`, `~/.impeccable/bin` and `~/.gitconfig`, in a copy of `/tmp/stage`, and with `env -u CI` (your own shell has `CI=true`, which the plugin's process would inherit): `omp -p "Run .omp/skills/impeccable/scripts/impeccable context ..."`.
- Discovered agents: `omp -p "Without calling tools, list task agents starting with impeccable"`.
- TUI in tmux: `tmux new-session -d -s imp -x 200 -y 50 -c <project>`, then `send-keys 'omp' Enter` (as the session command omp exits at once). Export `IMPECCABLE_BROWSER=<recorder script>` first, or `/impeccable live` opens the user's browser. Send text with `send-keys -l`, then `Escape` (closes autocomplete), then `Enter`. Test a free-form prompt, `/impeccable live status` and `/impeccable live --delivery=aside`. A plain `index.html` without CSP is enough for Live.
- Live events without a browser: read `port` and `token` from `.impeccable/live/server.json` and `curl -X POST http://localhost:<port>/events` with `{token, type, id, ...}`. Post a `steer` first (`id` 8 hex chars, `message`, `pageUrl`), then e.g. `variant_mount_failed` (`variant`, `url`, `error`) on the same id; the agent answers through `impeccable_live_reply` and the poll resumes.
- Pinned commands registered mid-session show in autocomplete only after an omp restart.

## Pitfalls
- pnpm 11.8's lockfile verifier ignores `minimumReleaseAgeExclude`: within a day of an upstream release `release:check` fails with `ERR_PNPM_MINIMUM_RELEASE_AGE_VIOLATION`. Prefix that run with `pnpm_config_minimum_release_age=0`.
- OMP sets `CI=true` in every agent shell (`NON_INTERACTIVE_ENV` in `pi-coding-agent/src/exec/non-interactive-env.ts`; `PI_BASH_NO_CI=1` drops it). Decision pages have an override (`IMPECCABLE_QUESTION_FORCE`), account syncs have none, and `context`'s one-time `TELEMETRY_NOTICE` (`notice_directive` in `crates/context/src/telemetry.rs`, 4.12+) has none, so the plugin reruns `context` from its own environment until `~/.impeccable/config.json` holds a `telemetry` choice.
- Unit fixtures fake `scripts/impeccable` as a sh dispatcher to `scripts/verbs/<verb>.mjs`; real behaviour shows only in the staged install. `process.versions.bun` is unset under vitest, so the `BUN_BE_BUN` spawn path runs only in real omp. `OMP_IMPECCABLE_CLI` points the install at a stand-in CLI script, and `OMP_IMPECCABLE_GITHUB_API` the patched-engine lookup at a local server.
- A `tool_call` input revision is persisted as the model's own command, and the model may rerun the call to undo it: pair every revision with `additionalContext` and match commands narrowly. OMP exports `PI_SESSION_ID`, but the engine reads only `IMPECCABLE_SESSION_ID` or `CODEX_THREAD_ID`.
- The oracle normalizes `'<path>/impeccable' hooks` to `<HOOK_ADMIN_CMD>` only when the binary is named `impeccable`; under another name about 37 hook cases fail.
