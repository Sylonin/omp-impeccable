# Changelog

## Unreleased

- Mark `impeccable_live_reply`'s `file` parameter as not a cwd-relative path (`x-omp-path: false`). OMP 19.4.10 refuses a tool command after the shell has changed directory when a path-like parameter is relative or omitted, and `file` is relative to the project root and optional. `impeccable_live_complete` has no path-like parameter.
- Hide `impeccable_live_reply` and `impeccable_live_complete` from subagents that have no `bash`. OMP adds every extension tool to every subagent and sends them as full schemas when `bash` is missing, which inflates the subagent's first prompt. Subagents with `bash` and the main session are unchanged. A user-written agent without `bash` that lists one of these tools in its `tools:` line loses it.
- Pass Impeccable's one-time usage-data notice on to the agent. `impeccable context` prints it (`TELEMETRY_NOTICE`) until the user has been told, but never while `CI` is set, and OMP sets `CI=true` in every agent shell, so OMP users were never told. While `~/.impeccable/config.json` holds no telemetry choice, the plugin reruns `context` from its own environment after the agent's run and adds the line to the result. That run records the user as told, as upstream's does.
- Add `--channel=stable|beta` to `/impeccable install` and `/impeccable update`. Impeccable 4.13 saves the channel in the user config, and later installs and updates follow it.
- Stop `/impeccable install` and `/impeccable update` when `.omp/skills/impeccable` holds a `patches` folder. Both replace the whole folder, as upstream's own install and update do, so they would delete a project's own patched engine and its patches. The message says how to switch to the stock skill anyway.
- Draw the plugin's output as its own OMP cards, in the terminal and in Tern. `impeccable_live_reply` and `impeccable_live_complete` results show the event id, the reply status or session outcome, the changed file and that polling resumed, instead of the launcher's raw output. `/impeccable` help, hooks, update and failure output keeps its line breaks and is tinted by severity. Design hook notes render as Markdown and fold after five lines. Needs OMP 19.2.0 or later: earlier versions lack the pi-tui JSX runtime and cannot load the plugin.
- Poll live mode with `live-poll --json`. Impeccable 4.11 then records an accepted variant within two seconds instead of holding the poll for the whole account upload, and puts the page it was saved to on the event. The plugin shows that page with the accept (`Saved to Impeccable: <url>`).
- Type-check against `@oh-my-pi/pi-coding-agent` 19.4.10.
- Keep `/impeccable` help, usage, hooks and poll-failure output out of the model's context. The user still sees it in the transcript. Needs OMP 19.0.0 or later; older versions also send it to the model.
- Ask before quitting OMP while the agent is still handling a live event, since quitting then can leave its unfinished edits in source files. Needs OMP 18.18.7 or later; older versions quit without asking.
- Run the bundled `impeccable` CLI for `/impeccable install` and `/impeccable update`. The plugin found it through the package's main entry, which Impeccable 4.x no longer has, so it always ran `npx impeccable@latest` instead of the version this plugin requires; it now reads the package's `bin`. Under compiled `omp` binaries, children spawned from `process.execPath` get `BUN_BE_BUN=1`.
- Run live mode through the skill's `scripts/impeccable <verb>` launcher (`live`, `live-poll`, `live-status`, `live-server`, `live-complete`). Current Impeccable skills no longer ship the `live*.mjs` scripts. Projects with an older installed skill must run `/impeccable update` first.
- Catch failures in the live poll `close` and `error` handlers and show them as a live error, so a throw no longer ends the OMP session.
- Clear the transient status line with OMP's managed `ctx.setTimeout` instead of a raw timer.
- Add `aside` live delivery (`/impeccable live --delivery=aside`), which adds events at the next agent step without skipping running tool calls. `steer` stays the default.
- Boot `/impeccable live` the way Impeccable 4.10's live reference requires: `live --allow-missing-context --dev-url --auto-config`, plus `--target <path>` when given. Live no longer stops for a missing PRODUCT.md or DESIGN.md, and a plain HTML or Vite page gets its live config written automatically. A request in words (`/impeccable live the pricing page`) goes to the agent, which infers the target.
- After the boot, tell the user the page URL in one line and open it in their browser when no page is connected yet, following Impeccable's browser order. A project's first Live session adds the first move (click anything, say what to change, press Go). The user also hears once about a live config the boot created, missing context files, and HTML files the config leaves out.
- Hand Live to the agent when the boot finds no page URL (start or find the dev server, then boot again) or does not finish (`config_missing`, `config_invalid`, `no_page`, `target_selection_required`), with the boot's output in the message. `no_page` exits non-zero and was shown as a plain failure before.
- Require `impeccable` ^4.13.4. The 3.x CLI follows only one redirect, so `/impeccable install` and `/impeccable update` failed with `Download failed: invalid zip data` once the skill bundle moved behind a second redirect. CLIs before 4.6 also lack the `omp` provider. 4.10 set the live, hook and subagent contracts this plugin follows, and 4.11 to 4.13 keep them. Upstream 4.11's pause after three live-poll timeouts does not apply here: the background poll spends no agent turns while it waits. Since 4.13, live Apply works only while an agent polls; the plugin's background poll counts.
- Add `foundations` (the product-foundations roadmap that Impeccable 4.10 routes through the skill) to completions, help and `/impeccable pin`.
- End `/impeccable update` with the project's `impeccable doctor` report, as upstream's `impeccable update` does, plus a pointer to `/impeccable doctor` when the update installed a new version. Nothing is repaired by the update.
- Send free-form `/impeccable <request>` text and a bare `/impeccable` to the skill, as upstream routing expects, instead of warning `Unknown Impeccable command`. Add `generate`, `doctor`, and the `teach` alias to completions.
- Install upstream's OMP build (`--providers=omp`), which uses `/impeccable` command syntax and `.omp/skills/impeccable` paths, instead of the Codex build, which uses `$impeccable`.
- Install the shipped Impeccable subagents (finish reviewer, motion reviewer, documenter, asset producer, manual edit applier) into `.omp/agents`, converted from their Claude Code definitions. OMP has only a `tools` allowlist, so a Claude `disallowedTools` list (the finish reviewer denies Write, Edit and NotebookEdit) becomes the default built-in tools minus the matching OMP tools; extension and MCP tools stay available, as upstream intends.
- Give the converted subagents `skills: []` and `memory: false` unless upstream sets those keys. OMP otherwise hands every subagent the parent's whole skill list and its recalled memories; these agents read the skill's files by path and use neither. MCP tools stay available. Projects get the new definitions on their next `/impeccable install` or `/impeccable update`. Older OMP ignores both keys.
- Run `/impeccable hooks <action>` through the skill launcher, and run the design detector hook after `edit` and `write` tool calls (5 s limit) and at the end of each agent run (30 s limit) once `/impeccable hooks on` has recorded consent. The limits match upstream's manifests. Both events carry the OMP session id. From Impeccable 4.13.4 the end-of-run pass checks only the files the agent changed with `edit` and `write` in this session and reports each finding once per session. Earlier versions also find UI files written through the shell, dating the session from its UUIDv7 id.
- Mark upstream's "not wired" hook lines (`hooks on`, `hooks status`) as covered while the design hook is active, both in `/impeccable hooks` output and when the agent runs the launcher's `hooks` verb. Upstream counts only harness manifests, which OMP does not have.
- Mark the `MANUAL_DETECTOR_REQUIRED` request in `impeccable context` output as covered while the design hook is active, for every entry point rather than only `/impeccable` commands.
- Prefix bash commands that run the launcher's `build-phase` verb with `IMPECCABLE_SESSION_ID`, as upstream does for Gemini, so the end-of-run hook pass can remind the agent of an unfinished comp build. A note tells the agent the extension added the export.
- Send `variant_mount_failed` and `carbonize_cleanup` live events to the agent, matching upstream's list of events that need an agent reply. Previously they only raised a notification and nobody handled them.
- Add `error` and `force` to `impeccable_live_complete` for `live-complete --error` and `--force`.
- Serve Impeccable's decision page (`serve-question`) and component review (`component-review serve`) when a user with a desktop is in the session. OMP sets `CI=true` in every shell, which Impeccable reads as no browser, so both refused. The plugin now exports `IMPECCABLE_QUESTION_FORCE=1` for the session's shells at session start, leaving commands unchanged and a user-set value alone, and opens each served page once in the user's browser, following Impeccable's browser preference order.

## 0.1.0 - 2026-06-21

Initial OMP-native release, adapted from `pi-impeccable`.

- Add `/impeccable` OMP command backed by upstream `impeccable`.
- Publish plugin metadata under `omp.extensions`.
- Stage upstream Codex-flavored Impeccable skills and store the managed project copy at `.omp/skills/impeccable` without vendoring skill files.
- Run `/impeccable live` polling in the background so OMP stays usable.
- Inject Impeccable live events and command work as hidden extension messages, not visible user prompts.
- Add `impeccable_live_reply` and `impeccable_live_complete` tools for live event responses.
- Add quiet live status UI via OMP extension status for `/impeccable live`.
- Add OMP-native `/impeccable pin` and `/impeccable unpin` command shortcuts.
- Treat upstream hook manifests as non-native and direct users to OMP live mode instead.
- Add transient status feedback for queued Impeccable commands without replacing live status.
- Stop argument autocomplete after the first word so `/impeccable craft foo` cannot collapse back to `/impeccable craft`.
- Handle `stop live` and `/impeccable stop` quietly.
- Summarize `/impeccable status` instead of dumping raw JSON.
