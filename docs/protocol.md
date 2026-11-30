# claude CLI formats: transcripts and stream-json

Verified on **claude CLI 2.1.301** and, for live turns, **2.1.332**, 2026-11-30, by reading real transcripts with `jq` and running probes.
"Live" means captured from a real process; "schema" means read from the CLI's bundled zod schemas
(strings in the binary) because a live capture wasn't possible (see *Probes*).
Test fixtures live in `Packages/QuadKit/Tests/QuadModelsTests/Fixtures/`.

## 1. On-disk transcripts

Path: `~/.claude/projects/<encoded-cwd>/<session-id>.jsonl`. `<encoded-cwd>` is the cwd with every
character outside `[A-Za-z0-9]` replaced by `-` (`/Users/me/.x` → `-Users-me--x`; confirmed in the
binary: `replace(/[^a-zA-Z0-9]/g,"-")`). Subagent transcripts live in
`<encoded-cwd>/<session-id>/subagents/agent-<agentId>.jsonl` (+ `.meta.json`), alongside
`tool-results/` (large tool outputs spilled to files) and `custom-title.json`.

One JSON object per line. Entry `type` counts across 179 top-level transcripts on this Mac:

| type | count | notes |
| --- | --- | --- |
| assistant | 77708 | **one content block per entry**; blocks of one API response share `message.id` |
| user | 46810 | prompts, tool results, meta/injected text |
| attachment | 43900 | injected context; part of the uuid chain |
| last-prompt | 13996 | `{lastPrompt, leafUuid, sessionId}` — appended repeatedly, last wins |
| custom-title | 13513 | `{customTitle, sessionId}` — last wins |
| queue-operation | 10940 | `{operation: enqueue/dequeue, content?, timestamp, sessionId}` |
| atis-latch, bridge-session, api-request, api-request-blob, api-request-shape, data-flow-records, data-flow-incomplete, mode, relocated, file-history-snapshot, file-history-delta, tools-used, pr-link, worktree-state, cost-state, frame-link, derived-from, artifact-* | various | internal bookkeeping; keep raw |
| agent-name | 7118 | `{agentName, sessionId}` |
| system | 3885 | subtypes: `stop_hook_summary` (3571), `api_error`, `compact_boundary`, `informational`, `local_command`, `model_refusal_fallback` |

**No `summary` entries exist in current transcripts** (legacy format `{type:"summary", summary, leafUuid}`;
we still decode it). Session titles come from `custom-title` (and `agent-name`), the last one in the file.

### Chained entries (user / assistant / attachment / system)

Common fields: `uuid`, `parentUuid` (null at the root), `sessionId`, `cwd`, `timestamp`
(ISO-8601 with ms, `2026-11-30T10:00:00.030Z`), `isSidechain`, `userType` (`external`), `version`,
`gitBranch`, `entrypoint` (`cli`, `claude-desktop`, `sdk-ts`, ...), `slug` (sometimes).

- **Chaining**: each entry's `parentUuid` is the previous entry's `uuid`; attachments sit in the chain too.
  `last-prompt.leafUuid` points at the current leaf. Rewinds/edits leave dead branches in the file,
  so the "live" conversation is the path from the leaf back to the root.
- **Compaction**: a `system`/`compact_boundary` entry has `parentUuid: null` and
  `logicalParentUuid` = the pre-compaction leaf, plus `compactMetadata {trigger, preTokens, postTokens, ...}`.
  It's followed by a `user` entry with `isCompactSummary: true` holding the summary text.
- **Sidechains**: `isSidechain: true` only appears inside `subagents/agent-*.jsonl`; those entries also
  carry `agentId` and the parent's `sessionId`. Main transcripts have `isSidechain: false` throughout.
- **Meta**: `user` entries with `isMeta: true` are injected (command caveats, reminders); don't show as typed input.
  User string content also starts with tags like `<task-notification>`, `<system-reminder>`,
  `<local-command-caveat>`, `<local-command-stdout>`.

### `message` and content blocks

`assistant.message`: `{id, type:"message", role, model, content:[block], stop_reason, stop_sequence, usage, ...}`
(+ `container`, `context_management`, `diagnostics`, `stop_details`). Entry also has `requestId`, sometimes `effort`.

`user.message.content` is **either a string or an array** (string 2907×, arrays otherwise).

| block | shape |
| --- | --- |
| text | `{type:"text", text}` |
| thinking | `{type:"thinking", thinking, signature}` — `thinking` is **empty** on disk (redacted); signature present |
| tool_use | `{type:"tool_use", id:"toolu_…", name, input:{…}, caller:{type:"direct"}}` |
| tool_result | `{type:"tool_result", tool_use_id, content, is_error?}` — `content` is a string (~78%) or an array of `text`/`image`/`tool_reference` blocks; `is_error` may be absent or null |
| image, document | on user entries |

Tool inputs seen: `Edit {file_path, old_string, new_string, replace_all}`, `Write {file_path, content}`,
`Bash {command, description?, timeout?}`, `Read {file_path, offset?, limit?}`. **MultiEdit doesn't occur**
in current transcripts (we still parse `{file_path, edits:[{old_string,new_string,replace_all?}]}`).

User entries carrying a tool_result also have `sourceToolAssistantUUID` and **`toolUseResult`**
(structured output; object, array, string or null). Shapes:
- Bash: `{stdout, stderr, interrupted, isImage, noOutputExpected, …}`
- Edit: `{filePath, oldString, newString, originalFile, structuredPatch, userModified, replaceAll}`
- Write: `{type:"create"|"update", filePath, content, originalFile, structuredPatch, userModified}`
- Read: `{type, file}`
- `structuredPatch`: `[{oldStart, oldLines, newStart, newLines, lines:["-old","+new"," ctx"]}]`

### Live ownership: `~/.claude/sessions/<pid>.json`

`{pid, sessionId, cwd, startedAt, procStart, version, kind:"interactive", entrypoint, name, nameSource,
status:"busy"|"idle", updatedAt, statusUpdatedAt, messagingSocketPath, bridgeSessionId, formerNames, …}`
(times are epoch ms). Sibling files `<pid>.<sha256>.key` are **secrets — never read them**.

## 2. stream-json (`claude -p --input-format stream-json --output-format stream-json --verbose`)

### Environment gotcha (important for the driver)

A child `claude` inherits the parent's env. Spawned from inside a Claude desktop session, the inherited
`ANTHROPIC_API_KEY`/`ANTHROPIC_BASE_URL`/`CLAUDE_CODE_*` vars took over auth (`apiKeySource:
"ANTHROPIC_API_KEY"`) and failed. With `env -i` the CLI used its own login (`apiKeySource: "none"`).
On this Mac `~/.zshenv` also exports `ANTHROPIC_API_KEY`, so a login-shell launch uses that key.
The driver should build the child env deliberately: start from the user's login-shell env (for `PATH`) and
strip `CLAUDECODE`, `CLAUDE_CODE_*`, `CLAUDE_AGENT_SDK_*`, and inherited `ANTHROPIC_BASE_URL`.

### Output lines (stdout)

Every line has `type`; most have `session_id` and `uuid`. Live order for one turn (2.1.332, recorded in
`stream-turn-recorded.jsonl` / `control-can-use-tool-recorded.jsonl`):
`system/hook_started`×N, `system/hook_response`×N (SessionStart hooks), the `initialize` `control_response`
(if we sent one), `system/commands_changed`, `system/init`, then per API request: `system/status`
(`{"status":"requesting"}`), `stream_event`s with `assistant` lines interleaved, `rate_limit_event`, then
after a tool runs a `user` tool_result and the next `system/status`; finally `result`.

**One `assistant` line per content block: yes (live).** Each carries the single finished block, shares
`message.id` with its siblings, has `stop_reason: null`, and arrives **after the block's last
`content_block_delta` but before its `content_block_stop`** (the synthesized fixture had it after the stop).
The final `stop_reason` only appears in the `message_delta` stream event.

- `rate_limit_event` (live, top-level type; decodes as `.unknown`): `{rate_limit_info:{status, resetsAt,
  rateLimitType, overageStatus, …}, uuid, session_id}`, once per API request after `message_stop`.
- `system/commands_changed` (live): `{commands:[{name, description, …}]}`. `system/thinking_tokens` (live):
  `{estimated_tokens, estimated_tokens_delta}` while a thinking block streams.

- `system/init` (live; `apiKeySource:"none"` when using the CLI login): `{cwd, session_id, model, tools:[String], mcp_servers:[{name,status,source}],
  permissionMode, apiKeySource, claude_code_version, slash_commands:[String], agents:[String], skills,
  plugins, output_style, capabilities:[String], memory_paths, …}`. Emitted at the start of **each turn**.
  Not emitted if no user message is sent.
- `assistant` (live): `{type, message:{…same as disk…}, parent_tool_use_id, session_id, uuid, timestamp?,
  error?, request_id?, is_api_error_message?, api_error_status?}`. On auth failure the CLI emits a synthetic
  assistant message (`model:"<synthetic>"`, `error:"authentication_failed"`, `is_api_error_message:true`).
- `user` (live): `{type, message, parent_tool_use_id, tool_use_result?, isSynthetic?, session_id, uuid, timestamp}` —
  note snake_case `tool_use_result` here vs `toolUseResult` on disk.
- `stream_event` (live, `--include-partial-messages`): `{type, event, parent_tool_use_id, uuid, session_id,
  api_message_id, thinking_display?, ttft_ms?}` where `event` is a raw Messages API SSE event: `message_start`,
  `content_block_start`, `content_block_delta` (`text_delta`, `thinking_delta`, `signature_delta`,
  `input_json_delta{partial_json}`), `content_block_stop`, `message_delta {delta:{stop_reason}, usage}`,
  `message_stop`. Live details: **thinking is redacted while streaming too** — `thinking_delta.thinking` is
  `""` with an `estimated_tokens` count (and `thinking_display:"updates"` on the envelope), and the finished
  `assistant` thinking block has empty `thinking` + a `signature`. The first `input_json_delta` is `""`, and
  the fragments are pretty-ish JSON (`{"file_path": "…"`); tool_use blocks carry `caller:{type:"direct"}`.
- `result` (live): `{subtype, is_error, result, session_id, duration_ms, duration_api_ms, num_turns,
  total_cost_usd, usage, modelUsage, permission_denials, stop_reason, terminal_reason, …}`.
  **An auth failure arrived as `subtype:"success"` with `is_error:true`** — always check `is_error`.
  Verified live (two turns in one process): `usage` is **per turn** (summed over the turn's API calls), while
  `total_cost_usd` and `modelUsage` are **cumulative for the process** — per-turn cost is the difference.
- `system/permission_denied` (schema): `{tool_name, tool_use_id, agent_id?, decision_reason_type?, message}`.
- `control_request`, `control_response`, `control_cancel_request`, `keep_alive` — below.

### Input lines (stdin)

User turn (live): `{"type":"user","message":{"role":"user","content":"…"}}`.

### Control protocol

Requests in either direction: `{"type":"control_request","request_id":"<id>","request":{"subtype":…}}`.
Replies: `{"type":"control_response","response":{"subtype":"success","request_id":"<id>","response":{…}}}`
or `{"type":"control_response","response":{"subtype":"error","request_id":"<id>","error":"…"}}`.
The CLI's success/error replies also carry `pending_permission_requests` and `pending_user_dialog_requests`.

**initialize** (live): send `{"type":"control_request","request_id":"req_init_1","request":{"subtype":"initialize"}}`
(optional fields: `hooks`, `sdkMcpServers`, …). Reply payload keys: `commands [{name, description, argumentHint}]`,
`agents`, `models [{value, resolvedModel, displayName, description, supportsEffort, …}]`, `account {tokenSource, apiProvider}` (signed in live: `{email, organization, subscriptionType, apiProvider}`), `pid`, `claude_code_version`, `current_permission_mode`, `output_style`,
`available_output_styles`, `session_state`, `capabilities`, ….
**`initialize` is not required**: an `interrupt` sent first was answered successfully, and a plain user
message runs without it. It's useful to fetch commands/models up front.

**interrupt** (live): `{"type":"control_request","request_id":"req_int_1","request":{"subtype":"interrupt"}}` →
success with `{"still_queued": …}`.

Unknown subtype (live) → `{"subtype":"error","request_id":"req_bogus","error":"Unsupported control request subtype: no_such_thing"}`.

**can_use_tool** (live for Write; full field list from the schema; sent BY the CLI when `--permission-prompt-tool stdio`
and a tool needs approval). Live, a Write in the cwd with `--permission-mode default` sent only
`{subtype, tool_name:"Write", display_name:"Write", input, description:"hello.txt", permission_suggestions:
[{type:"setMode", mode:"acceptEdits", destination:"session"}], tool_use_id}` — no `title`/`decision_reason`.
It arrives **after the whole API response** (`message_stop` + `rate_limit_event`), i.e. after the `assistant`
line holding that tool_use. After our allow the tool runs at once: `user` tool_result, then the next request.
Schema shape:
```json
{"type":"control_request","request_id":"<id>","request":{"subtype":"can_use_tool",
 "tool_name":"Write","input":{"file_path":"…","content":"…"},"tool_use_id":"toolu_…",
 "permission_suggestions":[…], "blocked_path":"…", "decision_reason":"…", "decision_reason_type":"…",
 "title":"…", "display_name":"…", "description":"…", "agent_id":"…", "mcp_server":{…},
 "classifier_approvable":true, "requires_user_interaction":true, …}}
```
Required: `tool_name`, `input`, `tool_use_id`; the rest optional. `decision_reason` may contain ANSI escapes.
Answer (allow verified live; we send exactly this with `updatedInput` = the original input):
```json
{"type":"control_response","response":{"subtype":"success","request_id":"<id>",
 "response":{"behavior":"allow","updatedInput":{…},"updatedPermissions":[…]}}}
{"type":"control_response","response":{"subtype":"success","request_id":"<id>",
 "response":{"behavior":"deny","message":"…","interrupt":false}}}
```
`updatedInput` is optional in the 2.1.301 schema; we send the original input when unchanged (older CLIs
required it). `toolUseID` and `decisionClassification` (`user_temporary`/`user_permanent`/`user_reject`) are
also accepted.

**control_cancel_request** (schema): `{"type":"control_cancel_request","request_id":"<id>"}` — the CLI withdrew
a pending request (e.g. a can_use_tool after an interrupt); dismiss its dialog and don't answer.

Other request subtypes the CLI understands from hosts: `set_permission_mode {mode}`, `set_model {model}`,
`set_max_thinking_tokens`, `mcp_*`, … (not used yet). Permission modes: `default`, `acceptEdits`,
`bypassPermissions`, `plan`, `dontAsk`, `auto`. **This Mac's default is `auto`** (classifier approvals),
so pass `--permission-mode default` when you want every ask to reach the approval UI.

## Probes

**Signed in (2.1.332, 2026-11-30):** a haiku turn and a Write permission round-trip were recorded with the
`CLIDriver`-equivalent flags plus `--no-session-persistence` and a clean env (`env -i HOME USER PATH`), then
sanitized (paths → `/Users/me`, `/private/tmp/quadnode-probe`; hook output redacted; command/tool/model lists
trimmed to 3; signatures shortened). `control-can-use-tool-recorded.jsonl` includes **our** stdin allow reply
inline, right after the `can_use_tool` line. The live tests in `QuadDriverTests/LiveCLITests` repeat both
probes whenever `claude auth status` reports signed in.

### Earlier (unauthenticated, 2.1.301)

Neither the CLI's own login (`claude auth status`: OAuth session expired) nor the `ANTHROPIC_API_KEY`
from `~/.zshenv` (401 "Invalid API key") could authenticate, so no model turn completed. Captured live:
init/hook/status events, the auth-error assistant + result, and initialize/interrupt/error control responses.
The `can_use_tool` request, `stream_event` partials and a successful turn are **synthesized from the CLI
schema** (fixtures `*-synthesized.jsonl`). Re-capture them after `claude auth login` with:

```sh
cd /private/tmp/quadnode-probe && printf '%s\n' \
 '{"type":"user","message":{"role":"user","content":"Create hello.txt here containing hi"}}' \
 | env -i HOME="$HOME" PATH="$HOME/.local/bin:/usr/bin:/bin" claude -p --input-format stream-json \
   --output-format stream-json --verbose --include-partial-messages --model haiku \
   --no-session-persistence --permission-prompt-tool stdio --permission-mode default
```
(stdin must stay open to answer the can_use_tool; use a FIFO or the driver.)

## 3. QuadDriver notes

- `FileHandle.bytes` on a pipe holds data back until its buffer fills or the writer closes (verified: every
  interactive test hung), so the driver reads stdout/stderr through `readabilityHandler` bridged to an
  `AsyncStream<Data>` and splits on LF only (`bytes.lines` would also split on raw U+2028 inside JSON strings).
- The stdin write end has `F_SETNOSIGPIPE`, so writing after the CLI exits throws instead of killing the app.
