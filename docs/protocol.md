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
| queue-operation | 10940 | `{operation: enqueue/dequeue/remove, content?, timestamp, sessionId}`; `remove` has `reason` (`absorbed_mid_turn`), `commandUuid`, `deliveryId` |
| atis-latch, bridge-session, api-request, api-request-blob, api-request-shape, data-flow-records, data-flow-incomplete, mode, relocated, file-history-snapshot, file-history-delta, tools-used, pr-link, worktree-state, cost-state, frame-link, derived-from, artifact-* | various | internal bookkeeping; keep raw |
| agent-name | 7118 | `{agentName, sessionId}` |
| system | 3885 | subtypes: `stop_hook_summary` (3571), `api_error`, `compact_boundary`, `informational`, `local_command`, `model_refusal_fallback` |

**No `summary` entries exist in current transcripts** (legacy format `{type:"summary", summary, leafUuid}`;
we still decode it). Session titles come from `custom-title` (and `agent-name`), the last one in the file.

### Chained entries (user / assistant / attachment / system)

Common fields: `uuid`, `parentUuid` (null at the root), `sessionId`, `cwd`, `timestamp`
(ISO-8601 with ms, `2026-11-30T10:00:00.030Z`), `isSidechain`, `userType` (`external`), `version`,
`gitBranch`, `entrypoint` (`cli`, `claude-desktop`, `sdk-ts`, ...), `slug` (sometimes).
`gitBranch` is `"HEAD"` outside a git repository (and when detached); current CLIs write the envelope fields
near the end of the line, after `message`/`toolUseResult`. `cost-state` lines carry the cumulative `totalCostUSD`
(plus durations, line counts and `modelUsage`); the newest one in the tail is the session's cost so far.

- **Chaining**: each entry's `parentUuid` is the previous entry's `uuid`; attachments sit in the chain too.
  `last-prompt.leafUuid` points at the current leaf. Rewinds/edits leave dead branches in the file,
  so the visible history (`Transcript.activePath`) is the chain from the leaf back to the root.
- **Compaction**: a `system`/`compact_boundary` entry has `parentUuid: null` and
  `logicalParentUuid` = the pre-compaction leaf, plus `compactMetadata {trigger, preTokens, postTokens, ...}`.
  It's followed by a `user` entry with `isCompactSummary: true` holding the summary text.
- **Sidechains**: `isSidechain: true` only appears inside `subagents/agent-*.jsonl`; those entries also
  carry `agentId` and the parent's `sessionId`. Main transcripts have `isSidechain: false` throughout.
- **Permission mode**: every `user` entry (meta ones too) records `permissionMode`, the mode the CLI ran that turn in
  (`default`, `auto`, `plan`, `acceptEdits`, `bypassPermissions`, ...); a separate `permission-mode` line
  (`{"type":"permission-mode","permissionMode":"auto","sessionId":"…"}`, no chain fields) marks a change, e.g. to
  `plan` after the last prompt. When it continues a session QuadNode uses whichever of the two comes last in the file
  (`lastPermissionMode`; §3).
- **Meta**: `user` entries with `isMeta: true` are injected (command caveats, reminders); don't show as typed input.
  User string content also starts with tags like `<task-notification>`, `<system-reminder>`,
  `<local-command-caveat>`, `<local-command-stdout>`.
- **Tag-wrapped user text** (non-meta entries; QuadNode's `UserText.parse` classifies each text block):
  - `<system-reminder>…</system-reminder>` is injected context: alone in a block, as the first of `[reminder, prompt]`
    blocks, or leading a single block (`<system-reminder>…</system-reminder>\n\nthe prompt`). Hidden; the rest is the
    prompt. Host-synthetic entries (`turnOrigin: "host_synthetic"`, `promptSource: "sdk"`, written by the desktop app)
    are reminders, often followed by `<side-sessions-event>…</side-sessions-event>`: news about linked sessions that
    starts a turn. Shown as a collapsed "Note from linked sessions".
  - Slash commands: `<command-name>/x</command-name>\n<command-message>x</command-message>\n<command-args>…</command-args>`
    (either of the first two may come first, args optional), their output in the next entry as
    `<local-command-stdout>…</local-command-stdout>`. Shell (`!`) commands: one block
    `<bash-input>ls</bash-input><bash-stdout>…</bash-stdout><bash-stderr>…</bash-stderr>` (`turnOrigin: "human"`).
  - `<task-notification><task-id/><tool-use-id/><output-file/><status>completed</status><summary>…</summary>
    [<result>…</result>]</task-notification>` (`turnOrigin: "task_notification"`, `origin.kind: "task-notification"`)
    starts a turn when a background task or agent stops.
  - `<cross-session-message from="local_…" from-name="…">…</cross-session-message>` (also `name=`): another session's
    message. `<pasted_content id="…">…</pasted_content id="…">` wraps text the user pasted (it is a typed prompt).
    Others seen: `<create-pr-command>`.
  QuadNode shows these as one-line event rows (expandable to the output/summary/text; a command's output entry is
  folded into its command's row) that never start a turn: they belong to the turn before them, and turn usage doesn't
  split at them. Unknown tags are an event only when the block is wholly wrapped in one tag (typed HTML stays a
  prompt). A prompt made only of `image` blocks is a prompt too (bubble "Image", thumbnail when the base64 data is inline).
- **Prompts sent mid-turn** (`attachment.type: "queued_command"`): a prompt the user sends while a turn runs is absorbed
  into that turn, not started as a new one. The CLI writes a `queue-operation` `enqueue` (not chained), then a chained
  attachment at the point it was delivered, then `queue-operation` `remove` with `reason: "absorbed_mid_turn"`:
  `{"type":"attachment","parentUuid":…,"uuid":…,"attachment":{"type":"queued_command","prompt":"please build it first",
  "source_uuid":…,"delivery_id":…,"commandMode":"prompt","origin":{"kind":"human"},"timestamp":…,"humanTurn":true},
  "rendered":[{"content":"<system-reminder>\nThe user sent a new message while you were working:\n…"}],"renderedRole":"system"}`.
  `prompt` is a string or (with images) an array of content blocks. `origin` is absent in `-p` stream-json sessions
  (which write `rowSource: "local"`, `hostsOwnTurn: true` instead), and `humanTurn`/`delivery_id` only on newer CLIs.
  The same attachment carries other queued input: `commandMode: "task-notification"` (`origin.kind`
  `task-notification` or absent), `origin.kind: "peer"` (a subagent's hand-back, `commandMode: "prompt"`) and
  `origin.kind: "coordinator"` (no `commandMode`). QuadNode (`QueuedCommand.isHumanPrompt`) shows only
  `commandMode: "prompt"` with `origin.kind` `human` or absent, as a user bubble captioned "Sent during turn" that
  doesn't start a turn. stream-json stdout emits **nothing** for an absorbed prompt (no `user` echo, no system subtype;
  probed with 2.1.332): the turn simply continues and ends with one `result`, so the fold marks a prompt sent while
  `isTurnRunning` as queued itself.
- **Still queued** (`queue-operation`): the owner writes `enqueue` the moment a prompt is sent; the attachment (or
  the `user` entry after a `dequeue`) only when the agent takes it up (seconds to minutes later; the attachment
  carries the enqueue's timestamp but is written later). Shapes: `enqueue {content?}` (no id; `content` missing for
  some SDK prompts), `dequeue {}` (no id, no content), `remove {content, reason, commandUuid, deliveryId}` (reasons
  `absorbed_mid_turn`, `delivered_to_agent`; `commandUuid` = the attachment's `source_uuid`; CLIs from mid-2026 wrote
  `remove` with no content or id). The same queue carries task notifications, `<agent-message>`s,
  `<cross-session-message>`s, injected `<system-reminder>`s and raw `/command` text, and the CLI dequeues prompts
  before task notifications. QuadNode (`InputQueue`) replays these lines: `dequeue` takes the item whose text the
  next `user` entry has, else the oldest non-notification; `remove` takes the oldest with its content (the oldest of
  all without one); an attachment takes the oldest with its prompt, and a `commandUuid`/`source_uuid` resolves only
  once; repeated identical lines count once. Typed prompts still queued (`UserText.parse` → prompt, not a
  `/command`) show at the end of the transcript as queued prompts, except in a hosted session's resumed history.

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
(times are epoch ms). `status` is `busy`, `idle`, `waiting` (+ `waitingFor`) or `shell`; see §5 for every field and
how QuadNode turns them into a phase. Sibling files `<pid>.<sha256>.key` are **secrets — never read them**.

### Turn-ending asks (desktop app)

Sessions run by the desktop app (live record / envelope `entrypoint:"claude-desktop"`) end a turn with a tool call
named `mcp__ccd_turn__wrap_up` (match the suffix `ccd_turn__wrap_up`), input `{recap, ask?, actions?:[{label,
action?}], blocked?}`. A non-empty `ask` means the turn waits on the user's decision; the owner's live status is still
just `idle`. On disk: one assistant entry holding the tool_use, then a user entry with its tool_result (+
`toolUseResult`), usually a final assistant text, a `system` row and metadata lines. The tool name also appears in
`data-flow-records` and `tools-used`, `api-request-shape` and `api-request-blob` lines (written type-first), which
aren't assistant entries. The answer is the next typed user prompt (a string such as the clicked action's label);
`<system-reminder>`-wrapped notifications, meta entries and tool results are not answers. A later wrap_up without
`ask` closes the question.

QuadNode (`TranscriptScanner.PendingAsk`, tail pass) takes the newest main-agent wrap_up: its trimmed `ask` becomes
`SessionSummary.pendingAsk` unless a typed prompt follows it. Only chained lines (not type-first) containing the tool
name are decoded. The board and the Needs You collection count such a session as needing you while nothing runs it (no
busy hosted session, owner not busy) and it was modified within `SessionBoard.activeWindow` (14 days); Done still wins.
The transcript shows each main-agent wrap_up (QuadModels' `WrapUp`: trimmed recap, ask, action labels; nil when it has
neither recap nor ask) as a read-only card, not a tool, moved to just after its turn's last main-agent text as the
desktop app shows it (`WrapUpPlacement`, Full, Compact and Messages modes). On a live session on another node whose
owner takes prompts (`RemoteSendMode`, §7), the newest box with an ask and no prompt (typed or queued) after it
(`WrapUpPlacement.answerableID`) gets working choices (`WrapUpResponder`, `WrapUpChoiceButtons`): a click sends the
action's label as the prompt (what the desktop app sends), a `takeOverPrompt` for a session another app has open there,
since an unanswered ask alone doesn't block a takeover (§5 `canTakeOver`). Off while a turn runs there or a choice is
sending; older boxes keep labels. On the Mac that has the session the same box works too: a hosted session takes the
label as its next prompt (off while a turn runs, a send is in flight or an approval waits); a stored Claude session is
resumed here (nothing has it open) or continued in QuadNode without the confirmation (another app has it open and
`TakeOverBlocker` allows it; a caption says so), selected, and sent the label (`Workspace.wrapUpResponder(for:)`,
`answerWrapUp`); a refusal shows as the Continue in QuadNode refusal alert. OpenAI sessions and sessions given up to
another Mac keep labels.

### AskUserQuestion

Agents (CLI and desktop app alike) ask the user multiple-choice questions with the built-in `AskUserQuestion` tool. Its
tool_use input: `{questions:[{question, header, options:[{label, description, preview?}], multiSelect}]}` (1–4 questions,
2–4 options each; `preview` is an optional mockup or snippet). The user may pick options or type their own answer.
On disk the turn waits after the assistant entry holding the tool_use (the owner's live status is `waiting`,
`waitingFor:"input needed"`); the answer is the tool_result, in a user entry whose `toolUseResult` is
`{questions, answers, annotations?}`: `answers` is keyed by each question's text, the value a string (one label, labels
joined with `,` or `, `, or the user's own text) or, for multiple choice answered in the terminal, an array of labels;
`annotations` (seen sometimes) maps a question to `{preview}` of the chosen option. The tool_result text repeats the
answers: `Your questions have been answered: "<question>"="<answer>", "<question>"="<answer>". You can now continue
with these answers in mind.`, or `The user answered: "<question>"="<answer>". Read the answers carefully — …` when an
answer isn't one of the labels (free text, `[User did not answer this question — …]`, `[No preference]`). A few
entries carry no `toolUseResult`, only that text. A denied or interrupted call gets an `is_error` tool_result.

QuadNode reads the input as QuadModels' `AskUserQuestion` (questions without text and options without a label are left
out; missing header, description, preview → nil, missing `multiSelect` → false) and the answers with
`AskUserQuestion.answers(from:)`: `toolUseResult.answers` first, else the `"question"="answer"` pairs of the text;
labels that match an option are chosen, the rest is the user's own text. The transcript shows the call as a question
card (`AskUserQuestionCard`, in Full, Compact and Messages modes, never in a tool group): header chip, question, options
with their descriptions and previews, single or multiple choice, the chosen options and own text once answered, waiting
until then. `TranscriptScanner.PendingAsk` treats the newest main-agent AskUserQuestion like a wrap_up ask: its first
question is `SessionSummary.pendingAsk` (so the board, the reason line and `NodeSession.pendingAsk`) until a tool_result
for its tool_use id or a typed prompt follows; whichever of the two tools was called last decides. A hosted session's
question is answered from its `can_use_tool` request (§2, "Answering AskUserQuestion"). The newest unanswered main-agent
question of a stored session here or a session on another Mac (`QuestionPlacement.answerableID`; none with a prompt after
it) takes picks too, then one button, "Have QuadNode take over the session", sends the answers as the next prompt by the
wrap_up choices' route (`NextPromptRoute`: resume or continue in QuadNode here, the remote composer's route there;
off with its reason when there's none, or while that Mac's hosted session has approvals waiting). It's a prompt, not a
tool_result, because the process that asked is gone after a takeover: `AskUserQuestion.answerPrompt`, `My answers to your
questions:` (or `My answer to your question:`) then one `"<question>"="<answer>"` line per question, as the CLI phrases its
result. A session another app has open while it waits on the question would fail the usual takeover rule (its owner is
`waiting`, §5 `canTakeOver`), so this button alone has an exception: an owner waiting for input on that very question
may be taken over (`TakeOverBlocker.check(…answering:)`; on another Mac the owner decides, §7 Takeover), and the card
then warns not to answer it in that app afterwards (`TakeOverBlocker.questionWarning(app:)`). Older and answered
questions stay read-only.

### Desktop app session ids (`DesktopAppLink`)

The desktop link `claude://claude.ai/epitaxy/<local id>` takes the app's `local_<uuid>` ID.
QuadNode gets that ID from two read-only sources.

- Each live desktop CLI process can report a `hostSessionId` in its registry record. Several processes can have
  the same CLI session open, including a terminal process that has no desktop ID.
- Each profile saves `claude-code-sessions/<account uuid>/<org uuid>/local_<uuid>.json` under its user-data
  directory. QuadNode decodes `sessionId` (the filename stem), `cliSessionId` (the transcript ID), and `isArchived`
  from matching files. A desktop `/clear` replaces the saved CLI ID, so the previous transcript may lose its link.

On 2026-12-01, this Mac had 345 such files under `~/Library/Application Support/Claude` and seven under
`~/Library/Application Support/claude-keeper/instances/tetricus`. Every local ID matched its filename.
Fifteen standard-profile records lacked a CLI ID. QuadNode indexes the standard directory, the corresponding
`Claude-3p` directory when present, Keeper's instance directories, and user-data directories identified for running
desktop instances. Each CLI ID keeps every matching profile and local ID.

A live host ID takes precedence over saved IDs. A known local ID with an uncertain profile can still go to the
registered link handler, which may show its own instance chooser. When the session has several possible local IDs,
each has its own link and QuadNode offers a choice. Without a local ID, the session has no desktop link.

The workspace marks a session archived only when all relevant saved records say `isArchived: true`. If live desktop
IDs are known, every one must have an archived record and none may have an unarchived match. A missing flag counts
as false. Archiving suppresses the session's pending ask for the board, sidebar, status and Dock badge. A live
process that reports `waiting` still counts. The sidebar row and Status inspector show the “Archived” mark.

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
- `prompt_suggestion` (live, 2.1.339; only when asked for: `initialize` with `promptSuggestions: true`, or the
  `--prompt-suggestions` flag, which also needs `-p` and stream-json output): `{type, suggestion, uuid, session_id,
  written_at}`, the predicted next prompt (e.g. `"yes, add logging"`), right after a turn's `result`. Not after every
  turn: none came after a first turn that ended without a question. The desktop app shows it as its composer's
  placeholder (Tab fills it in); it's never written to the transcript, so only the process's host sees it.
  `set_prompt_suggestions_paused` (`{paused}`) pauses it at runtime. QuadNode asks for it in every `initialize`
  (`StreamMessage.promptSuggestion`; an empty suggestion decodes as unknown), keeps the latest on the hosted
  session's fold until the next prompt, and shows it in `PromptComposer`.
- `control_request`, `control_response`, `control_cancel_request`, `keep_alive` — below.

### Input lines (stdin)

User turn (live): `{"type":"user","message":{"role":"user","content":"…"}}`.

### Control protocol

Requests in either direction: `{"type":"control_request","request_id":"<id>","request":{"subtype":…}}`.
Replies: `{"type":"control_response","response":{"subtype":"success","request_id":"<id>","response":{…}}}`
or `{"type":"control_response","response":{"subtype":"error","request_id":"<id>","error":"…"}}`.
The CLI's success/error replies also carry `pending_permission_requests` and `pending_user_dialog_requests`.

**initialize** (live): send `{"type":"control_request","request_id":"req_init_1","request":{"subtype":"initialize"}}`
(optional fields: `hooks`, `sdkMcpServers`, `promptSuggestions` (QuadNode sends `true`), …). Reply payload keys: `commands [{name, description, argumentHint}]`,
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

**Answering AskUserQuestion** (verified live, CLI 2.1.329, 2026-12-10, haiku, `--permission-prompt-tool stdio
--permission-mode default`): the CLI sends a `can_use_tool` with `tool_name:"AskUserQuestion"`, `display_name`, the
tool's `input`, `tool_use_id` and `requires_user_interaction:true` (no suggestions). Answer with an allow whose
`updatedInput` is the original input plus `answers`, keyed by each question's text, the value the answer as a string
(several labels joined with `", "`, the user's own text as is):
```json
{"type":"control_response","response":{"subtype":"success","request_id":"<id>","response":{"behavior":"allow",
 "updatedInput":{"questions":[…],"answers":{"Which color?":"Blue","Which size?":"Large"}}}}}
```
The tool then returns at once: tool_result `Your questions have been answered: "Which color?"="Blue", "Which
size?"="Large". You can now continue with these answers in mind.` with `tool_use_result` `{questions, answers}` (the
answers exactly as sent), and `tool_result_meta [{id, permission_decision:{decision:"accept",
source:"user_temporary"}}]`. A multiple-choice `"Apple, Banana"` came back unchanged; an answer that isn't a label
(`"Green, actually"`) gave `The user answered: "Which color?"="Green, actually". Read the answers carefully — …`. A
deny declines the question (an `is_error` tool_result with the message). QuadNode's hosted session shows the request as
`AskUserQuestionApprovalCard` (pick, toggle + Submit, or own text; Deny) and builds the reply with
`AskUserQuestion.answeredInput`; the board's Allow/Deny buttons leave such a request alone, and another Mac only sees the
question (an allow over §7 carries no input).

**control_cancel_request** (schema): `{"type":"control_cancel_request","request_id":"<id>"}` — the CLI withdrew
a pending request (e.g. a can_use_tool after an interrupt); dismiss its dialog and don't answer.

Other request subtypes the CLI understands from hosts: `set_permission_mode {mode}`, `set_model {model}`,
`set_max_thinking_tokens`, `mcp_*`, … (not used yet). Permission modes: `default`, `acceptEdits`,
`bypassPermissions`, `plan`, `dontAsk`, `auto` (`claude --help` 2.1.332 lists `manual` instead of `default`, but
`default` is still accepted). **This Mac's default is `auto`** (classifier approvals, from `permissions.defaultMode`
in `~/.claude/settings.json`). Without `--permission-mode` the CLI applies that setting itself: probed 2.1.332, the
`init` line said `permissionMode: "auto"` with no flag and `"default"` with `--permission-mode default`. Pass
`--permission-mode default` when you want every ask to reach the approval UI (the live tests do).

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
- Launch flags: `-p --input-format stream-json --output-format stream-json --verbose --include-partial-messages
  --permission-prompt-tool stdio`, plus `--model`, `--resume <id>` (`--fork-session`), `--name` and
  `--permission-mode` as needed (`CLIConfiguration.arguments`). The permission mode
  (`CLIConfiguration.permissionMode(setting:recorded:)`): an explicit choice in Settings wins; otherwise (Settings'
  default, "Follow agent settings") a continued session (resume, fork, Continue in QuadNode/takeover) gets the mode its
  transcript last recorded (the newest `user` line's `permissionMode` or a later `permission-mode` line), if the CLI
  accepts that value; otherwise no flag, so the CLI applies its own
  `defaultMode` and allow/deny rules. A session another app ran in `auto` therefore keeps running in `auto` here.

## 4. Session guard (hooks)

Verified on **claude CLI 2.1.332**, 2026-11-30, with real processes (probes + `QuadGuardCore` e2e in
`/private/tmp/quadnode-guard`, hooks installed only in that project's `.claude/settings.local.json`).

**Model (what the UI says).** There is no owner and no lock: any number of apps may have a session open.
Whoever sends the next message continues it; every other app that had it open is then behind, and its next prompt
is refused until it reloads (or the user sends the same message again to override). "Continue in QuadNode" only opens
the session in QuadNode alongside the other app — until QuadNode writes a turn, the other app's next prompt is
accepted, and then it's QuadNode that is behind. QuadNode shows a session open in several processes ("Open in N
apps"; `SessionProcessStatus.otherOwners`, from every live registry record for the session), a note above a hosted session's
composer while another app also has it open, and names that app on the refused-prompt row.

### Hook contract (command hooks)

The CLI runs each command through a shell, as its **own child** (the hook's parent pid is the CLI process),
with the hook JSON on stdin (stdin is closed after it). Inputs seen live:

```json
SessionStart:     {"session_id","transcript_path","cwd","hook_event_name":"SessionStart","source":"startup"|"resume"|"clear"|"compact"}
UserPromptSubmit: {"session_id","transcript_path","cwd","prompt_id","permission_mode","hook_event_name":"UserPromptSubmit","prompt"}
Stop:             {"session_id","transcript_path","cwd","prompt_id","permission_mode","effort":{"level"},"hook_event_name":"Stop",
                   "stop_hook_active":false,"last_assistant_message","background_tasks":[],"session_crons":[]}
```
`prompt_id` equals the `promptId` the CLI writes on that prompt's user entry (and on every user entry of the turn,
tool results included). Assistant entries carry no `promptId`.

Environment of a hook process (relevant parts): **`CLAUDE_PID`** = the CLI process's pid, `CLAUDE_CODE_ENTRYPOINT`
(`sdk-cli` for `-p`, `cli` in a terminal, `claude-desktop` in the desktop app; equals the `entrypoint` written on
that process's entries), `CLAUDE_CODE_SESSION_ID`, `CLAUDE_PROJECT_DIR`, `CLAUDE_ENV_FILE` (SessionStart only).

**Blocking a prompt** (UserPromptSubmit): either print `{"decision":"block","reason":"…"}` and exit 0, or write the
reason to stderr and exit 2. Both show the reason to the user; the exit-2 form prefixes it with the hook command path,
so the guard uses the JSON form. On stream-json the client gets
```json
{"type":"system","subtype":"informational","content":"UserPromptSubmit operation blocked by hook:\n<reason>\n\nOriginal prompt: …",
 "level":"warning","prevent_continuation":true,"prompt_submit_outcome":{"kind":"blocked_by_hook","prompt_kept":false,"reason":"<reason>"}, …}
{"type":"result","subtype":"success","is_error":false,"num_turns":0,"result":"UserPromptSubmit operation blocked by hook:\n…", …}
```
and the process keeps running. `{"continue":false}` (`stopped_by_hook`) keeps the prompt in the session, so
it is not a block. The prompt is **not** written to the transcript, but the CLI writes a **chained** `system`
row for it: `{"type":"system","subtype":"informational","content":…,"promptSubmitEnding":{"ending":{"kind":
"blocked_by_hook","reason"},"promptKept":false},"parentUuid":<that process's leaf>}`, plus queue-operations and
often a `last-prompt` whose `leafUuid` is that row.

### What a process writes between Stop and its next UserPromptSubmit

- When UserPromptSubmit runs, **this prompt's user entry is not in the file yet** (also true for a session's
  first prompt: the file doesn't exist until then).
- After the Stop hook: `last-prompt`, `session-owner`, `atis-latch`, `data-flow-records`, a chained
  `system/stop_hook_summary` (it records the Stop hooks, so it always follows them), `cost-state`; on the next
  submit two `queue-operation`s (enqueue/dequeue). Other bookkeeping (`custom-title`, `file-history-snapshot`,
  `mode`, `api-request*`, attachments) can appear anywhere.
- User entries that are not prompts: `isMeta`, `isCompactSummary`, tool results, `turnOrigin`
  `task_notification`/`peer` (`promptSource:"system"`), and local commands (`<command-name>`,
  `<local-command-stdout>` content). Assistant entries with `model:"<synthetic>"` are placeholders.
- A resumed process wrote its `last-prompt` checkpoint only on exit in our runs (a fresh one writes it per turn).

### How the guard decides (`QuadGuardCore`)

- Hooks: SessionStart, Stop, UserPromptSubmit, SessionEnd (all `quadnode-guard <event>`).
- Owner: `CLAUDE_PID` if it is an ancestor of the hook; else the nearest ancestor whose
  `~/.claude/sessions/<pid>.json` names the session. State: `~/Library/Application Support/QuadNode/guard/
  <sessionId>.<pid>.json` records the transcript byte offset and inode, own `prompt_id`s, whether the process has
  seen a foreign turn or loaded a stale branch, and the last blocked prompt hash.
- SessionStart (except `compact`) starts a fresh record at the transcript’s current end. Stop and UserPromptSubmit
  scan entries appended since the recorded offset (at most the last 8 MB). Positive evidence is a prompt user
  entry whose `promptId` this process never submitted, or a prompt/model reply written by a different `entrypoint`.
  Metadata, system, attachments and meta/command/notification entries are ignored. Own interrupted turns
  are recognized by `promptId`.
- Stop advances the offset and remembers any foreign turn it found. A later Stop preserves that evidence even
  after the entry falls outside the scan window. UserPromptSubmit blocks on new or remembered evidence until
  the session reloads or the user deliberately resends the blocked prompt. Allowed prompts advance the record.
- The same prompt sent again within 120 s of a block goes through (and advances the record).
- Missing state, a missing/replaced/truncated transcript, bad input or no owner: allow (and record).

**Moved sessions** (`GuardStore+Moved`, `GuardEngine+Moved`; §9). A session moving or moved to another node has a
mark, `<guard dir>/moved/<sessionId>.json` (`MovedMark {moveID, targetNodeID, targetNodeName, state: pending |
committed | moved, snapshotSize, at}`), written atomically (temp file renamed into place) by the owning node's
QuadNode. While it exists the guard refuses **every** prompt for that session, in any process on this Mac, whether it
started before or after the mark and whether or not its owner is found (`GuardCommand` checks the mark before looking
for one; `GuardEngine.handle` checks it first, even without a transcript path). The reason is
`SessionGuard.movedReason(to:)`: "This session was moved to ‹target name, or "another Mac" when empty›. Continue it
there, or reclaim it in QuadNode on this Mac." There is no send-again escape. `isGuardReason` matches it by prefix
(`isMovedReason`), so QuadNode shows the refusal as an error row, not as "Continued elsewhere — reload to send". A
mark that can't be read fails open. Only the helper installed from a build that knows marks checks them; an older
installed helper is replaced at launch (`GuardInstaller.refreshHelperIfOutdated`, while the guard is installed) or by
turning the guard off and on, and moving away needs it current (§9).

### The stale branch a block leaves behind (repaired by appending a checkpoint)

The CLI's `--resume` loads the branch of the newest `last-prompt` checkpoint when usable, else of the **last
chained row in the file**. A block makes the blocked process's notice (hanging off its stale leaf) the last row,
and that process writes a checkpoint on it, at once or when it exits (QuadNode's Reload stops it, so it does).
So a fresh `--resume` by any client loads the session **without** the other process's newer turns, until that
process writes again after it (another turn, or its exit-time checkpoint if it closes later). Verified:
- other app still open → fresh resume answered "NONE" to "what word did I ask you to remember";
- other app closed after the blocked window's process ended → "PEACH";
- other app closed first, then QuadNode's Reload (its process exits and checkpoints its notice) → stale again.
`--resume-session-at <uuid>` only truncates the branch the loader already picked ("No message found with
message.uuid of …" for a uuid on another branch), and `--resume <path>.jsonl` writes to that copy, not the session.

**Repair** (`QuadGuardCore.StaleBranchRepair`, the only write QuadNode makes to a transcript besides installing a
moved one, §9): when the transcript
ends in a refused-prompt notice with newer turns off its branch and the newest `last-prompt` doesn't lead to them,
append exactly one `{"type":"last-prompt","leafUuid":<newest row of the branch holding the newer turns>,"sessionId":…}`
(the CLI's own shape, `lastPrompt` omitted as the CLI sometimes does) with `O_APPEND` in a single `write()`, preceded
by `"\n"` if the file doesn't end with one. Nothing else is read-modified, truncated or reordered; otherwise no write.
The next `--resume` then loads the newer branch.

**Hook order around load and exit** (verified e2e on 2.1.332 in `/private/tmp/quadnode-repair-e2e`):
- **SessionStart runs after the CLI has loaded the transcript** (session `1325e6ef-…`: the resumed process's prompt
  was chained to the notice), so a repair made there can't fix the process being started.
- **SessionEnd runs after the exiting process's last writes**: for a blocked process stopped with SIGTERM, the
  transcript size seen by the SessionEnd hook equaled the final size, with its notice, exit `last-prompt` (on the
  notice) and `cost-state` already written (session `2478bf9c-…`). SessionEnd input:
  `{"session_id","transcript_path","cwd","prompt_id","hook_event_name":"SessionEnd","reason":"other"}`.

Hence the guard repairs in three places, each a no-op unless the dead end is positively detected, so they never
double up (once repaired, the newest checkpoint leads to the newer turns and detection says no):
- **SessionEnd** (`quadnode-guard session-end`, no owner lookup needed): repairs the dead end the exiting process
  leaves. Verified (session `60eb5541-…`): B blocked, B exits → one line `{"type":"last-prompt","leafUuid":
  "06cbd540-…"}` (A's newest row) appended after B's exit rows; a plain `--resume` then answered "PEACH", wasn't
  blocked, and appended nothing more.
- **SessionStart(`resume`)**: repairs too (covers a dead end left without SessionEnd, e.g. a crash or an install
  predating it), and still blocks that process's next prompt with `SessionGuard.staleBranchReason` because it
  already loaded the dead end.
- **QuadNode** repairs **before** it starts a `--resume` process (`Workspace.open` and Reload, after stopping the
  hosted session's agent), which also works without the guard installed. Verified: a fresh resume after it answered "PEACH".

### Timing

Helper (release build) ~5 ms per call (median, process launch included; 292 MB transcript, nothing new);
the CLI's own `stop_hook_summary` reported 10–11 ms. Worst case (8 MB tail parsed) ~53 ms.

### Hooks added while a process runs (hot reload)

Verified on **claude CLI 2.1.332**, 2026-11-30 (`/private/tmp/quadnode-hookreload`, Haiku, one long-lived
`-p --input-format stream-json` process held open on a fifo): prompt 1 with no project hooks; then the project's
`.claude/settings.local.json` got `UserPromptSubmit`, `Stop` and `SessionEnd` probe hooks; prompt 2, 5 s later,
**ran the new `UserPromptSubmit` and `Stop` hooks**, and a SIGTERM afterwards ran the new `SessionEnd` hook. So a
running process picks up hooks added to settings after it started (no restart needed). Nothing announces it: no
"hooks changed" line on stdout or stderr, and hooks other than SessionStart emit no `hook_started`/`hook_response`
on stream-json. Only project-local settings were changed in the probe (never `~/.claude/settings.json`); user
settings are assumed to reload the same way. `SessionStart` doesn't run again for a hook added mid-life.

Consequence for Continue in QuadNode: a process without a guard record (e.g. started before the guard was installed) isn't
protected yet even though its hooks are now loaded — its next prompt finds no record, creates one at the
transcript's current end and is allowed, so QuadNode's turns written before it would not count as foreign. It
becomes protected once any guard hook has written a record for that session and pid (its next prompt and Stop),
which is what `GuardStore.isGuarding` checks (a record written since the process started).

## 5. Session status signals

Verified on **claude CLI 2.1.332** (registry writers read from the binary; behaviour probed live with throwaway
`claude -p --input-format stream-json` runs in `/private/tmp/quadnode-status-probe/*`, Haiku) and against the live
sessions on this Mac (2.1.301–2.1.330 owners: desktop app and terminal), 2026-11-30. Code: `QuadSessions/Status/`.

### Registry `~/.claude/sessions/<pid>.json` (only `.json`; never the `.key` siblings)

| field | meaning |
| --- | --- |
| `pid`, `sessionId`, `cwd` | owner process and the session it holds (a `/clear` or resume can change `sessionId`) |
| `startedAt`, `procStart` | registration time (epoch ms; the desktop app's processes register ~20 s after launch) and the process's start as text. The CLI itself checks `procStart` to detect a recycled pid; QuadNode compares the pid's libproc start time with `startedAt` |
| `version`, `kind`, `entrypoint` | CLI version; `interactive` (anything else = background job); `cli`, `claude-desktop`, `claude-desktop-3p`, `local-agent`, `claude-vscode`, `sdk-cli`/`sdk-*`. The CLI's own surface grouping: kind ≠ interactive → background, desktop/3p/local-agent → desktop, vscode, else terminal |
| `status`, `statusUpdatedAt` | see below; `statusUpdatedAt` changes only with `status`, `updatedAt` with any field |
| `waitingFor` | only with `status:"waiting"`: `permission prompt`, `input needed` (an AskUserQuestion-style tool or MCP elicitation), `dialog open` (a local dialog such as `/config`), `sandbox request`, `worker request`, `goal proposal` |
| `name`, `nameSource`, `nameSince`, `formerNames` | session name (user/derived/auto) |
| `bridgeSessionId` (`session_01…`) | set while the session is linked to **Remote Control** (written on `RemoteControlLinked`, cleared on unlink). All desktop sessions here had one; the terminal session didn't |
| `hostSessionId` (`local_…`) | the desktop app's id for the session |
| `messagingSocketPath`, `peerProtocol`, `peerFeatures` | cross-session messaging socket (`/tmp/cc-socks/<pid>.sock`); not used |
| `state`, `detail`, `tempo` (`active`/`idle`/`blocked`), `needs` | written only behind a classifier feature flag; never seen on this Mac. Decoded tolerantly if present, not used |
| `jobId`, `parkedJobId`, `spare`, `logPath`, `agent`, `pidDomain`, `asksForConvertedSkills` | background jobs / internal |

`status` values (binary: interactive path `Q2()`; headless path maps `running→busy, requires_action→waiting, idle→idle`):
- **`busy`**: a request is loading **or delegated work is active** (background agents, remote agents, teammates,
  workflows), so an interactive/desktop owner stays busy after its turn ended while a background agent runs (seen live).
- **`waiting`** + `waitingFor`: a permission prompt or other dialog waits on the user (probe: a Write with
  `--permission-prompt-tool stdio` showed `waiting / permission prompt` until answered). **This is the only observable
  signal of a pending permission prompt in another app**; the transcript has nothing (the tool_use is just open).
- **`idle`**; **`shell`**: interactive owner idle while a background Bash still runs. A headless (`-p`/SDK) owner
  reports plain **`idle` while a background Bash runs** (probe), and runs a new turn (busy again) when its
  task-notification arrives.
- Registry changes landed within ~1 s of the event in every probe. No status exists for compaction or API retries.
- Files of crashed processes stay behind (the CLI removes its own on exit; none were stale on this Mac).

### Transcript tail

- **Tool in flight**: an assistant `tool_use` whose id has no `tool_result` yet. The tool_use is written when the
  model's block completes (before the tool runs), the result when it returns (probe: `sleep 12` → 12 s gap). Parallel
  calls are separate assistant entries. A typed prompt or `stop_hook_summary`/`turn_duration` ends the turn.
- **Model working**: after a typed prompt / tool result and before the next assistant entry, an `api-request` line
  (type-first, `querySource:"sdk"`, the main agent) marks the request; thinking/text blocks are only written when complete,
  so a long thinking block is invisible until it ends.
- **Subagents**: `Agent` (older: `Task`) tool_use with `input {description, subagent_type, prompt, run_in_background}`.
  Each subagent writes `<project>/<session-id>/subagents/agent-<agentId>.jsonl` (all entries `isSidechain:true`,
  `agentId`) plus `agent-<agentId>.meta.json` `{agentType, description, toolUseId, spawnDepth, requestShape:
  "foreground"|"background", model, …}` created at start; **current CLIs add `finished:true` at the end** (verified
  foreground and background), older ones never did (214 of 432 metas here lack it). Foreground result:
  `toolUseResult {status:"completed", agentId, agentType, toolsUsed, …}`.
- **Background tasks**: started = a tool_result whose `toolUseResult` has `backgroundTaskId` (Bash
  `run_in_background`) or `{isAsync:true, status:"async_launched", agentId, outputFile}` (background agent). Finished =
  `<task-notification><task-id>ID</task-id>…<status>completed|failed|killed</status>…` text, first as a
  `queue-operation` `enqueue` `content`, then as a user entry (`turnOrigin:"task_notification"`) that starts a new
  turn. A background agent notifies each time it stops (it can be continued). Output files live under
  `$TMPDIR/claude-<uid>/<encoded-cwd>/<session>/tasks/<id>.output`.
- **Errors**: `system/api_error {level:"error", error:{message, formatted, isNetworkDown, rateLimits}, retryInMs,
  retryAttempt, maxRetries}` while the CLI retries; a final failure is a synthetic assistant (`model:"<synthetic>"`,
  `error:"server_error"|"authentication_failed"|…`, `isApiErrorMessage:true`).
- **Usage limit** (`SessionProcessStatus.usageLimit(now:)`): the newest error is a synthetic assistant with
  `error:"rate_limit"` (text e.g. "You've reached your … limit." / "… resets 3pm (Europe/London)" /
  "…usage limit reached|<epoch>"), not an `api_error` retry, with no real response or typed prompt after it. The turn
  ends, so the session is idle (Paused, never needs-you). `resetsAt` (`UsageLimitReset`, from the full text): a 10-digit
  epoch after `|`, an ISO 8601 date-time, or "resets [at] H[:MM]am|pm" with an optional "(Area/City)" zone (the next
  such time after the error); anything else, or a time not within 8 days after the error, is none. Hidden once `resetsAt`
  passes. Only sessions with an owner record (the monitor's tail) or hosted ones; not published to other nodes.
- **Context**: the newest assistant's `usage.input_tokens + cache_read + cache_creation`. **Compaction** is only visible
  once done (`compact_boundary` with `compactMetadata {trigger, preTokens, postTokens, durationMs}`, often
  `precomputed`); nothing marks one in progress. Cost: newest `cost-state.totalCostUSD`.
- **Turn start**: the newest typed prompt or task-notification user entry.
- **Board timers** (`SessionProcessStatus.laneTimer(in:)`): Running = `turnStartedAt` while in flight (none for
  background work); Needs You = `waitingSince`: a hosted session's oldest pending approval's arrival or refused prompt
  (`waitingStartedAt`), else the registry's `statusSince` when `waiting`, else the last activity (an unanswered ask; also
  another node's sessions, from the published `lastActivityAt`).
- **Task list** (`SessionTaskList`, the agent's plan): main-agent `tool_use`s named `mcp__ccd_turn__update_plan` (desktop
  app) with `input {items:[{content, status:"pending"|"in_progress"|"completed"}…], scope}` (replaces the list),
  `{advance:true}` (completes the step in progress, starts the next pending one) or `{done:[n…], start:n}` (1-based), and
  `TodoWrite` (the CLI's) with `{todos:[{content, status, activeForm}…]}` (replaces it). The list is the newest replacing
  call with the later updates applied; it persists across turns until replaced. Each call is also written as an
  `api-request-blob` line (not an assistant entry, so not counted twice). Only the monitor's 1 MiB tail is read, so an
  update whose list lies before the tail is dropped and no list is shown until the next replacing call (never a wrong
  one). Not published to other nodes.

### Process tree (libproc)

`proc_listchildpids` (returns a count), `proc_pidinfo(PROC_PIDTBSDINFO)` (ppid, name, start time),
`proc_pid_rusage(RUSAGE_INFO_V2)` (CPU in **mach ticks**: multiply by the timebase, 125/3 on Apple Silicon). Under a
CLI process: long-lived servers started with it (MCP servers such as `aihistorykit-mcp`, `sourcekit-lsp` from the LSP
plugin) and, per tool command, a `zsh` (the user's shell) running the command (`zsh → sleep`). In-process subagents'
Bash commands are children of the same CLI. SessionStart hooks show up as short-lived `sh` children at launch. The desktop app's CLI (seen on 2.1.345, not on a
terminal CLI) also starts a long-lived helper lazily, the first time it needs git (16 s and 47 s after launch on two
sessions): `/bin/sh -c 'exec 3<&0; "$@" & watcher=$!; (read -r _ <&3; kill 0) & …' sh git -c … fsmonitor--daemon run`,
which lives until the CLI's stdin closes. QuadNode classifies a child as a **command** if it is a shell started more
than 15 s after the CLI whose arguments (`sysctl(KERN_PROCARGS2)`, read only for shells directly under the CLI) don't
include `fsmonitor--daemon`, else a **server**. Before that exception every desktop session that had touched git stayed
background work (Running) while idle, and could never be taken over. An idle
CLI uses ~0–0.5 % CPU; a busy one waiting on the network about the same, so CPU only helps confirm a stall.

### Phase (`SessionStatusRules`)

| phase | rule |
| --- | --- |
| inactive | no registry record (waitingForYou instead if an unanswered ask, §1, within 14 days) |
| stale | record but the pid is dead or recycled; or `busy` with no transcript write (main or subagent) for **15 min**, no tool command and < 2 % CPU |
| waitingForYou | `waiting` (reason = `waitingFor`); idle with an unanswered ask; hosted session with a pending approval / refused prompt |
| inFlight | `busy` (or a missing/unknown status) |
| backgroundWork | `shell`; `idle` with background tasks, running subagents or tool commands; `busy` after the turn ended with such work |
| idle | `idle` with none of the above |

Background tasks started before the owner's `startedAt` are ignored (they belonged to an earlier process).
**`canTakeOver`** (enables Continue in QuadNode): live owner not QuadNode, phase idle (or waiting for you on a turn-ending ask
alone: registry `idle`, §1; a registry `waiting` permission prompt still blocks), registry `idle` for ≥ **5 s**, transcript (and subagents)
untouched for ≥ 5 s, and no open tool, subagent, background task or tool command. Not observable: a long thinking/text
block in progress (looks like "requesting"), compaction in progress, which app window shows the session.

## 6. Following a transcript on another node (QuadNode's own protocol)

A session stays on the node (Mac) that owns it until it's moved to another node (§9); other nodes **follow** its
transcript, read-only, and only while it's open there (never at launch or in routine sync). Code: `QuadModels/Nodes/` (wire values),
`QuadSessions/Follow/TranscriptLineReader` (owner reading), `QuadLink` (`NodeLink+Following`, `+Serving`, `+Feed`,
`+Routing`, `Follow/TranscriptMirror`). Values are encoded with `NodeSnapshot.encoder()` (sorted keys, ISO-8601 dates)
and decoded tolerantly, so any transport can carry the same bytes; over Nearby each travels in its own message kind
beside `quadnode.snapshot`, every one with a `version` (1; a receiver ignores other versions):

| message | carries | from → to |
| --- | --- | --- |
| `quadnode.follow` (`TranscriptFollowMessage`) | `TranscriptFollow {followerNodeID, ownerNodeID, sessionID, cursor?, sentAt, isStopped, formats?}` | follower → owner |
| `quadnode.transcript` (`TranscriptChunkMessage`) | `TranscriptChunk {ownerNodeID, sessionID, startLine, lineCount, firstLine, payload}` | owner → follower |
| `quadnode.transcriptUnavailable` (`TranscriptUnavailableMessage`) | `TranscriptUnavailable {ownerNodeID, sessionID}` | owner → follower |

`sessionID` is the owner's `NodeSession.id`. Which route reaches a node is decided in one place
(`NodeLink.route(to:)`): Nearby while that node is connected, otherwise iCloud when it can be reached there (§8),
otherwise unreachable. The same values travel through iCloud as records (§8).

**Node ids.** Every value here addresses a node by `NodeInfo.id`, which is also its `NodeSnapshot` record's name in
`NodeSnapshots`. It's derived, not stored: the first 16 bytes of SHA-256 over `com.standalone.QuadNode.node-id.v1`, the
Mac's serial number and the macOS user id, formatted as a (version-8) UUID string (`NodeIdentityStore.Hardware`), so
every QuadNode instance of one user on one Mac is one node and a reinstall keeps it. The serial number never leaves the
hash. Without a readable serial the id minted into `node.json` is used; a test instance (below) always mints its own. Ids were all minted before; once the iCloud side has started, a node whose
`node.json` still holds that older id deletes that one record (`NodeCloudTransport.retire(nodeID:)`), then rewrites
`node.json` with the derived id (only after the delete was sent; otherwise it's tried again on the next start). Nodes
that see a `NodeSnapshots` record deleted stop listing that node unless Nearby has it. Anything another node keyed by
the old id (a follow, a mirror folder, organizer metadata of the old id's listed sessions) is not carried over.

**Snapshot version.** `NodeSnapshot.version` is 2 since ids are derived (`currentVersion`); a snapshot without a
`version` reads as 1. Receivers ignore snapshots below `minimumAcceptedVersion` (2), over Nearby and from iCloud alike:
a version-1 node is an older build under a minted id, the same Mac listed twice. Newer versions are kept. An ignored
node isn't listed and has no route, though an older build connected over Nearby still counts in "N Macs connected"
(that counts open connections) and can still follow this node's sessions. A node that isn't connected and hasn't been
heard from for a day (`RemoteNode.retention`) isn't listed (sessions, Settings), though its snapshot is kept; nothing
deletes its `NodeSnapshots` record on that account (only retiring an id does).

**Test instances.** A debug build started with `QUADNODE_NODE_DIRECTORY=<folder>` (release builds ignore it) is a test
instance: a second node on one Mac, its id minted into that folder (`NodeIdentityStore.testInstance(directory:)`). Its
`NodeInfo.testHost` (`testHostNodeID`, sent only when set; no version change) is the derived id of the Mac it runs on,
"" when the serial can't be read. A receiver keeps a test instance's snapshot only when that host id is non-empty and
equals its own Mac's id (its node id, or its own `testHost` when it's a test instance too, so two test instances on one
Mac see each other): `NodeInfo.accepts(_:)`, applied by `NodeLink.accepts(_:)` over Nearby, from iCloud and to the node
cache at load. Any other test instance is ignored like a too-old version, and more: its id is remembered, so its follows,
commands and moves are dropped unanswered, and its Nearby connection isn't counted as a connected Mac. Older builds
don't know the key and still list test instances (as another copy of that Mac) until updated. A test instance has no
iCloud side unless launched with `-nodes.testInstanceUsesCloud YES`.

**Node colour.** `NodeInfo.color` (optional, a `NodeColor` name: red, orange, yellow, green, mint, teal, cyan, blue,
indigo, purple, pink, brown) is the colour the user picked for that Mac (Settings, `nodes.color`); other nodes draw its
sessions' Mac label in it. Left out when none; a missing or unknown name decodes as nil. No version change: older
builds ignore the key. `NodeLink.color` is stamped into every published snapshot, and changing it republishes.

**Node load.** `NodeSnapshot.load` (optional `NodeLoad`, beside `power`): `cpuPercent` (whole-system CPU use, 0–100, from
`host_processor_info` tick deltas between two polls), `availableMemoryBytes` (free + inactive + purgeable pages from
`vm_statistics64`) and `totalMemoryBytes` (physical memory). Left out when nil (iOS, older builds, or a Mac's first
30 s); a missing or mistyped field decodes as 0 and a load that isn't an object as nil. No version change. Sampled on
the power monitor's 30 s poll (`MacPowerMonitor`, `MacLoadSampler`). Since a snapshot republishes on any change, the
figure is bucketed (`NodeLoad.published(after:…)`): CPU in steps of 10 %, memory in whole GiB (total snapped too), and a
published figure moves only once the raw reading is at least a full step away from it, then snaps to the nearest step,
so a Mac hovering at 35 % or around a GiB boundary keeps publishing the same bytes. Receivers show it as
"CPU 40 % · 9 GB free" (the Mac badge's tooltip, Settings ▸ Other Macs).

**Remote clients.** `NodeInfo.remoteClient` (`isRemoteClient`, sent only when true) marks an iPhone or iPad running the
remote client: it publishes a snapshot with no sessions so Macs can route to it (Nearby peer, iCloud freshness), but
receivers don't list it among the user's Macs (`RemoteNode.isListed`) or count it as a connected Mac
(`NodeLinkState.on(connectedNodes:)`). Older builds ignore the key and still list it.

**Lines and cursor.** The transcript is an append-only log with one writer (the owner), replicated by line index:
every newline-terminated line of the owner's file counts, from 0 (empty lines too); a partial trailing line is never
sent. `cursor` is the next line the follower needs (nil: it holds nothing). A chunk's `payload` is its raw lines joined
by `\n`, zlib-compressed (`NSData.compressed(using: .zlib)`); `firstLine` is the first line this owner sends for the
follow (above 0 when history was skipped).

**Follower.** Opening a remote session sends a marker with the mirror's cursor; it re-sends it every 30 s (heartbeat),
after every chunk that added lines (the ack), when the owner becomes reachable again, and once with `isStopped` when
the session is closed. A chunk is appended only when it continues the mirror: lines already held are skipped, a chunk
starting past the mirror's next line (or, for an empty mirror, not at `firstLine`) is dropped and the marker re-sent
with the real cursor. A refusal marks the follow unavailable.

**Owner.** Serves only sessions it publishes (`NodeSnapshot.isPublished`: listed, not hidden, not another node's) that
are `claude` sessions with a transcript file, or Codex sessions when the marker's `formats` has `codex` (below); anything
else gets `TranscriptUnavailable`. A follow lives for 90 s after
its marker's `sentAt` (capped at now); each follower of a session has its own feed. A feed opens the file at the cursor
(nil: at the first line after which at most ~4 MB of complete lines remain, or the last line if it alone is longer),
sends what's there (an empty chunk if nothing is, so the follower learns `firstLine` and that it's current), then polls
every 0.5 s (`TranscriptTail`, as live tails do) and sends new complete lines batched. It restarts at a marker's cursor
when that cursor is past what was sent, before where the feed started, or behind what was sent without having moved
since the follower's last marker (a lost chunk); a cursor in between is an ack. Expiry, a stop marker, a failed send or
the transport closing ends it.

**Codex sessions.** The CLI keeps no transcript QuadNode reads, so the owner copies the app server's history
(`thread/items/list`, or the older `thread/turns/list` / `thread/read`) into a feed file it serves like a transcript:
`<node folder>/CodexFeeds/<raw id>.jsonl` (`QuadSessions/Codex/CodexFeeds`, `CodexFeedFile`), never under `~/.codex`.
Each line is one history entry, `{"type":"codex-item","turnId":…,"item":{…},"startedAtMs":…,"completedAtMs":…}` (sorted
keys, times left out when unknown; `CodexTranscriptLine`). The file stays append-only: an entry whose line differs from
the last one written for its `turnId/item.id` is appended again, and a reader keeps the last line per key at the
position of its first. Every follow marker refreshes the file (no timer: the heartbeat and acks set the pace; a session's
refreshes never overlap and start at most every 5 s), appending what's new or changed in one `O_APPEND` write; after a
relaunch the last line per key is read back from the file, so only changes are appended. Feed files untouched for 30
days are deleted at launch. A follower that reads these lines says so in every marker with `formats: ["codex"]` (left
out when empty; tolerant decode, no version change), the same bytes over Nearby and iCloud; an older follower's marker
lacks it and is refused as before. The follower keeps a Codex session's mirror lines raw and rebuilds its view from all
of them (`TranscriptModel+RemoteCodex`). Codex sessions are follow-only: no control, takeover or move.

**Sizes.** A line over 256 KiB is shrunk before sending (`TranscriptLine.fitted`): decoded as JSON, its long strings
cut to a prefix plus `…[truncated N bytes]`, shorter each round, until it fits, so it stays valid JSON with the same
structure and decodes as the same entry (real transcripts have single lines over 2 MB: base64 images, big tool
results). Lines are grouped up to 1 MiB raw per chunk, then halved until the chunk's whole Nearby message (three base64
layers: chunk JSON, message JSON, envelope; about 2.45×) fits `NodeSnapshotMessage.wireByteBudget` (1,000,000 bytes,
under Nearby's 1 MiB frame); one 256 KiB incompressible line comes to about 640 KB on the wire.

**Mirror** (follower; `TranscriptMirror`): in the node's folder in Application Support (`<node folder>/TranscriptMirrors`,
so a test instance keeps its own), never in `~/.claude`:
`<owner node id>/<session id>.jsonl` holds the owner's lines from `firstLine` on (oversized ones shrunk), appended
whole in one write; `<session id>.json` holds `{firstLine, nextLine, byteCount, updatedAt}` (`updatedAt` = when the
owner last sent a chunk). If the lines file's size doesn't match `byteCount`, a partial last line is cut off and the
lines counted again. Mirrors untouched for 30 days are deleted when sharing starts. The transcript view reads the
mirror like a tailed transcript and shows "Earlier history isn't loaded" first when `firstLine` > 0.

## 7. Controlling a session on another node (QuadNode's own protocol)

A node following a session (§6) can also **control** it: send a prompt, answer the first pending permission request
(allow once or deny), and interrupt the turn. Only a session **hosted in QuadNode on its owning node** whose process is
running can be controlled. A session the desktop app, a terminal or another app has open there can be **taken over**
for a prompt: the owner runs the same Continue in QuadNode it would run locally (`TakeOverBlocker`, §4; re-checked when
the command arrives), then sends the prompt to the new hosted session, which is from then on controlled like any
other. A hosted session whose last prompt the session guard refused because another app continued it (§4) can be
**reloaded** from there, as its Reload button does on the owner. Anything else is follow-only. The owner allows all of this only while its Settings toggle "Allow my other Macs to
control sessions here" is on (`AllowControlFromOtherMacsSetting`, default off, and only while sharing is on), because
a prompt or approval from another Mac runs tools on the owner. Code: `QuadModels/Nodes/` (wire values), `QuadLink`
(`NodeLink+LiveState`, `+Control`, `+TakeOver` and `+Reload` (owner), `+Commands` (follower), `Follow/ControllableSession`),
and in QuadUI `HostedSession+Control` (the owner's hosted session), `TakeOver/Workspace+RemoteTakeOver` and
`+RemoteReload` (the owner's takeover and reload) and `Remote/RemoteControlPanel` + `RemoteSendMode` (the follower's view).
Values are encoded like §6's (`NodeSnapshot.encoder()`, tolerant decoding); over Nearby each has its own message kind
with a `version` (1):

| message | carries | from → to |
| --- | --- | --- |
| `quadnode.liveState` (`SessionLiveStateMessage`) | `SessionLiveState {ownerNodeID, sessionID, canControl, reason?, isTurnRunning, approvals: [{requestID, request}], takeOver?: {status: available \| blocked, reason?}, move?: {status: available \| blocked, reason?}, promptSuggestion?, continuedElsewhere?: {prompt, app?}}` | owner → follower |
| `quadnode.command` (`SessionCommandMessage`) | `SessionCommand {id, senderNodeID, ownerNodeID, sessionID, sentAt, kind, text? \| requestID + decision?}` | follower → owner |
| `quadnode.commandResult` (`SessionCommandResultMessage`) | `SessionCommandResult {commandID, sessionID, status: done \| rejected, reason?, detail?}` | owner → follower |

`reason` (`SessionControlReason`) is a raw string, kept as it came when unknown. Live-state reasons: `notHosted` (not
hosted in QuadNode there), `controlOff`, `notRunning`, checked in that order; approvals are sent only while
controllable. `takeOver` is sent only with `notHosted` and only while control is allowed: `available` when the owner
would run a `takeOverPrompt` or a prompt-less `takeOver` now (one rule for both), `blocked` with the reason in the owner's words (`TakeOverBlocker.message`: working,
waiting, guard not installed or not active in that app yet, just finished…); absent when it doesn't apply (no other app
has the session open, or an owner that predates it). A missing or unreadable `takeOver`, or a status this version
doesn't know, reads as absent. `questionTakeOver` (a tool_use id, absent when nil) is sent only while `takeOver` is
`blocked` and the app that has the session open waits on an AskUserQuestion that a takeover may answer anyway (below,
Takeover): that call's id; the follower then offers its question card's "Have QuadNode take over the session" for that
question only. Absent from an owner that predates it, so such an owner's followers keep the button off. `move` (the same shape, `SessionTakeOver`) says whether the follower may move the session
to itself now (§9): sent for hosted and not-hosted sessions alike, only while control is allowed and the app reports
an availability (`NodeLink.liveMoveAvailability`); `blocked` with `SessionMoveText.busy` while a move or takeover of
the session is under way, otherwise the owner app's answer (`Workspace.moveAvailability`, §9 Eligibility). Absent
for a session that can't move at all (not a published `claude` session, given up here, history only, or open on
another Mac) and from an owner that predates moving; a follower offers Move to this Mac… (holding ⌥ over the remote composer's button or the follow-only line's) only when it's present.
`promptSuggestion` is the hosted session's latest `prompt_suggestion` (§2), sent only while the session can be
controlled and no turn runs; the follower's composer shows it as the placeholder, as the owner's does. A session
another app hosts has none to send (the suggestion only reaches that app). Absent from an owner that predates it, and
dropped when fitting the state cuts strings that long.
`continuedElsewhere` is sent only while the session can be controlled and its hosted session's last prompt was refused
by the session guard because another app added turns since QuadNode loaded it (`BlockedPrompt.isContinuedElsewhere`;
not another hook's refusal, nor a moved session's, which reloading doesn't help): `prompt`, the refused text (empty
when it couldn't be taken back, and emptied rather than cut when fitting the state cuts strings that long, since a cut
prompt sent again would be another prompt), and `app`, the `SessionProcessStatus.App` raw value of the first other app
that still has the session open (as `NodeSession.ownerApp`; absent when none does). It goes away once the hosted
session reloads (here or by `reload`) or a prompt goes through. Absent from an owner that predates it; a missing or
unreadable one reads as absent, a missing prompt as empty.
Result reasons add `notFollowing`, `expired`, `busy`, `emptyPrompt`, `notWaiting`,
`notAllowed`, `noTurn`, `takeOverRefused` (detail: why, in the owner's words), `upToDate`, `reloadFailed` (detail: why),
`unknownCommand`. A command's `kind` is
`prompt` (`text`), `decision` (`requestID`, `decision {behavior: allow | deny, message?, interrupt?,
updatedPermissions?}`), `interrupt`, `takeOverPrompt` (`text`, and `answering`: the tool_use id of the AskUserQuestion the text answers,
absent when nil; an unreadable one reads as absent), `takeOver` (no other fields: the takeover alone, no prompt) or
`reload` (no other fields); any other kind, or a decision with another behavior,
decodes as unknown and is rejected. An owner that predates `takeOverPrompt` reads it as unknown, so it answers
`notHosted` (the session isn't hosted, checked first) — but a follower only sends it after a live state said
`available`, which such an owner never sends. An owner that predates `takeOver` (but has `takeOverPrompt`) does send
`available`, reads `takeOver` as unknown and answers `notHosted`; the follower's line for a `takeOver` rejected
`notHosted` or `unknownCommand` therefore says it may no longer be open there or that Mac may need a newer QuadNode. A
`takeOver` needs no new live-state field: `takeOver` above already states exactly its rules. An owner that predates
`reload` reads it as unknown and answers `unknownCommand` (the session is hosted); a follower only sends it after a
live state carried `continuedElsewhere`, which such an owner never sends. An allow carries no input: the owner allows the input it holds (the
follower's copy may have been shortened). A missing `sentAt` reads as the distant past.

**Live state (owner).** Sent to each node with a live served follow of the session: once when the follow starts (a
new served follow, not a feed restart), then whenever it changes, and only then (the owner remembers what it sent each
follower). While any follow is served, a watch observes (`Observations`) the hosted session found through
`controllableSession` (the app's closure: `Workspace.hostedSessions` by session id), the hosted session's process, turn
and pending approvals, `allowsRemoteControl`, and, for a session that isn't hosted, what `takeOverAvailability` (the
app's closure: `Workspace.remoteTakeOver`, macOS only) reads: the session's process status and the guard state. So
starting or stopping a hosted session, a turn starting or ending, approvals appearing or being answered, the setting
toggling, and a session another app has open becoming idle or busy each send a new state. Sends go out in order. An
approval's request travels as the CLI sent it (`PermissionRequest.raw`); when the message wouldn't fit a Nearby frame,
its long strings are cut as oversized transcript lines are (§6 Sizes), starting at 256 KiB and halving.

**Commands (owner).** A repeated command id (the last 256 are kept) gets the first result again and isn't run twice.
Otherwise a command runs only if all hold, else it's answered `rejected` with the first failing reason:

1. control is allowed (`controlOff`);
2. the sender has a live served follow of the session, so it's looking at current state (`notFollowing`);
3. `sentAt` is within 2 minutes of this node's clock (`expired`);
4. the session is hosted here (`notHosted`) and its process is running (`notRunning`); for a `takeOverPrompt` or
   `takeOver` to a session that isn't hosted, the takeover rules below instead (a `takeOverPrompt` to a hosted session
   is a plain prompt, a `takeOver` is simply `done`); a `reload` then follows the reload rules below;
5. by kind — prompt: non-empty after trimming (`emptyPrompt`) and no send already in progress (`busy`); it goes
   through the hosted session's own send path without touching the local composer's draft. Decision: one that would
   persist a rule (non-empty `updatedPermissions`) is refused (`notAllowed`); it must answer the **first** pending
   request, as local answering requires (`notWaiting`); allow uses the owner's input, deny an empty message as the
   card's default. Interrupt: only while a turn is running (`noTurn`). Unknown kind: `unknownCommand` (detail: its name).

`done` means the hosted session took it; the owner's own UI updates through the same paths (the user text appears, the
approval card goes away), and the follower sees the prompt when its transcript lines arrive.

**Takeover (owner).** A `takeOverPrompt` for a session that isn't hosted runs only if, after rules 1–3, its text isn't
empty after trimming (`emptyPrompt`), no other takeover of the session is under way (`busy`; a repeat of the one under
way is answered once, when it ends), and `takeOverAvailability` says `available` (`blocked`: `takeOverRefused` with the
reason as detail; absent: `notHosted`). The one exception: a `blocked` takeover still runs when the command's
`answering` equals what `questionTakeOver` (the app's closure: `Workspace.remoteQuestionTakeOver`) returns, i.e. the
owner app waits for input (`waiting`, `input needed`, the only owner, no subagents, background tasks or tool commands)
and that call is the session's pending AskUserQuestion (`SessionSummary.pendingQuestionID`, the transcript's newest
unanswered ask); `TakeOverBlocker.check(…answering:)` is that rule, used here and for the same card locally, and nowhere
else (wrap_up choices, the composer and Continue in QuadNode keep the strict rule). A stale or missing id is refused as
before; an owner that predates it ignores `answering` and refuses. The answer goes as the prompt because the process
that asked is left behind and its pending tool call with it; the other app still shows the question, so the follower's
card warns not to answer it there too. Then `takeOverSession` (the app's closure: `Workspace.takeOverForAnotherMac`, given
`answering`) runs Continue in QuadNode's own path (`startContinuation(takingOver: true, answering:)`: re-check with the
same exception, stale-branch repair, resume) but
doesn't select the new hosted session, so this Mac's window stays where it is, and doesn't show the local refusal
alert; once the process has started it sends the prompt through the hosted session's own send path. The result is sent
then: `done`, or `takeOverRefused` with why (the re-check's blocker message, or the start failure); `busy` if a local
Continue in QuadNode is already opening it. That usually takes a second or two, but a takeover that had to repair a
stale branch waits out the quiet period first, so the follower may show no answer before the result settles it. While
the new hosted session starts, its live state briefly says `notRunning`, then controllable.

A prompt-less `takeOver` follows the same rules (no `emptyPrompt` check, since there is no text, and never the question
exception, since it answers nothing: a `blocked` availability is always `takeOverRefused`) and shares "one takeover per
session at a time" with `takeOverPrompt`. `takeOverSession` is given no prompt: after the same continuation it answers
`done` once the hosted session's process is running, else `takeOverRefused` with the start failure.

**Reload (owner).** A `reload`, after rules 1–4, runs only if `continuedElsewhere` (the app's closure:
`Workspace.remoteContinuedElsewhere`, the same value the live state carries) says the hosted session is behind
(`upToDate` otherwise) and no other takeover or reload of the session is under way (`busy`; they share the one slot,
and a repeat of the one under way is answered once, when it ends). Then `reloadSession` (the app's closure:
`Workspace.reloadForAnotherMac`) does what Reload does locally: stops the hosted session and continues it from the
saved transcript in the same hosted session (`startContinuation(replacing:)`: re-check, stale-branch repair, resume),
without selecting it or showing the local refusal alert. The result is sent then: `done` once the process runs again,
`busy` if a local Reload or Continue is already opening it, or `reloadFailed` with why: the re-check refused (the other
app is working in it) or the start failed. After a refusal or failure the stopped hosted session is closed, so the
session is simply open in the other app again and the follower can take it over once that's allowed, rather than
being left with a hosted session nothing runs. The refused prompt stays on the owner's composer, as a local refusal
leaves it; the reload doesn't resend it. While the process restarts the live state briefly says `notRunning`.

**Follower.** `NodeLink.liveStates` keeps the latest state per followed session; leaving the session, the owner
becoming unreachable or refusing the follow clears it. `sendCommand(_:to:)` tracks each command in `sentCommands`:
`sending`, then `done` or `rejected(reason)` from the result, `noAnswer` after 15 s without one (a later result still
settles it), or `unreachable` at once when there's no route. The remote transcript view shows, while the follow is live
and the session can be controlled, the hosted session's composer (Send; Stop while a turn runs) and the first pending
approval with Allow / Deny only; the draft stays until the prompt is done, and a rejection or no answer is a short
line above the composer. While the live state says `takeOver: available`, it shows the composer too, whose Send sends
a `takeOverPrompt` (`RemoteSendMode`), with one line saying the prompt continues the session in QuadNode on that Mac;
a `blocked` takeover's reason is the one follow-only line. In both cases "Take Over" (`ComposerPrimaryAction.remote`,
`RemoteTakeOverPhase`) takes Send's place in the composer, or sits beside the follow-only line, and sends the prompt-less `takeOver`, or, while the
composer holds a message, the same `takeOverPrompt` as Send (the message isn't left behind): enabled while
`available` (tooltip: "Run it in QuadNode on <Mac>.", or "… and send your message."), disabled with the reason while `blocked`, a spinner from sending
until the live state says the session is hosted (then the normal controls show and the button goes); a refusal is the
usual short line (above the follow-only line too). The draft and the last command's line stay while the session
briefly can't be controlled (the takeover starting). Otherwise it shows one line saying why the session can only be
followed. While the live state has `continuedElsewhere`, a row above the composer (`RemoteContinuedElsewhereRow`) says
which app continued the session, as the owner's own row does ("Desktop app continued this session — Reload to catch
up"), with Reload, which sends `reload` (a spinner while it's sending); the refused prompt goes back into the composer
if it's empty (a prompt marked `done` isn't cleared from the composer when the refusal came first), to send again once
it has caught up. A reload's refusal is the usual short line, above the follow-only line too.

## 8. Following and control through iCloud (QuadNode's own protocol)

When two nodes aren't on the same local network, §6, §7 and §9 run through the user's private iCloud database (container
`iCloud.com.standalone.QuadNode`, the same SyncEngine/CKSyncEngine setup that carries `NodeSnapshot` records in zone
`NodeSnapshots`). The values are §6/§7's own bytes (`encoded()`, tolerant decoding); only the carrier changes. Code:
`QuadLink` (`Cloud/NodeCloudMessage` and its CloudKit form, `NodeCloudTransport` save/delete/send/fetch, `SyncEngineNodeCloud`,
`NodeCloudDataSource`; `NodeLink+CloudRecords`, `+CloudMessages`, `+CloudFollowing` (follower), `+CloudServing` (owner),
`+CloudLoop`, `+Routing`), `QuadModels/Nodes/TranscriptFeedHead`.

**Route.** `NodeLink.route(to:)`: Nearby whenever the node is connected on the local network; otherwise iCloud while
this node's iCloud side is on and the other node's iCloud snapshot is fresh: published within `cloudKeepAlive` (20 min)
+ `cloudInterval` (5 min) = 25 min, and its `power.asleepSince` is unset; otherwise unreachable. Every node republishes
its unchanged snapshot once 20 minutes have passed since its last publish (the keep-alive: the record's `updatedAt`
moves), so a quiet node still counts as up. Routes are re-evaluated when connections change, when iCloud snapshots
arrive, and every few seconds. The owner serves a follow over the route its marker came by; a marker by the other route
restarts the feed there from its cursor, so a follow moves between Nearby and iCloud without losing or repeating lines
(the mirror skips lines it holds). Commands are answered the way they came. The same limit
(`RemoteNode.isFresh(within:now:)`, `NodeLink.cloudFreshness`) decides whether a listed session's published status is
current: while its node is connected over Nearby, or was heard from within the limit by either path
(`RemoteNode.lastHeardAt`: the latest Nearby snapshot arrival or iCloud record `updatedAt`, so a keep-alive counts even
while the listed snapshot is an older Nearby one) and its listed snapshot isn't asleep, the phase, waiting reason,
activity and counts show as published; otherwise the session shows inactive (last known). The listing is rebuilt when
that limit passes, so a Mac that went silent stops showing as running.

**Zones and records.** Two zones beside `NodeSnapshots`, both created at start. Every record has the same fields:
`kind` (string), `senderNodeID`, `recipientNodeID`, `sessionID`, `updatedAt` (date written), `payload` (bytes: the
value's `encoded()`). A node acts only on records addressed to it (`recipientNodeID`) from another node.

| zone (record type) | kind | payload | writer → reader | record name | deleted by the writer when |
| --- | --- | --- | --- | --- | --- |
| `NodeRequests` (`NodeRequest`) | `follow` | `TranscriptFollow` | follower → owner | `follow.<hash>` | the follow stops, or moves to Nearby; or 180 s without a rewrite |
| | `feedHead` | `TranscriptFeedHead {ownerNodeID, followerNodeID, sessionID, endLine?, updatedAt}` | owner → follower | `feedHead.<hash>` | the served follow ends |
| | `unavailable` | `TranscriptUnavailable` | owner → follower | `unavailable.<hash>` | serving starts, or 180 s |
| | `command` | `SessionCommand` | follower → owner | `command.<command id>` | its result arrives, or 180 s |
| | `commandResult` | `SessionCommandResult` | owner → follower | `commandResult.<command id>` | the command record is deleted, or 180 s |
| | `move` | `SessionMove` (§9) | either node of a move → the other | `move.<hash>` over `sender \n recipient \n move id` | the move ended on the writer and the record is older than 180 s |
| `TranscriptTransfer` (`TranscriptTransfer`) | `chunk` | `TranscriptChunk` | owner → follower | `chunk.<uuid>` (written once) | the marker's cursor reaches its end line, or the follow ends or restarts |
| | `liveState` | `SessionLiveState` | owner → follower | `liveState.<uuid>` (written once) | a newer one is written, or the follow ends |
| | `moveChunk` | `SessionMoveChunk` (§9) | owner → receiver | `moveChunk.<move id>.<offset>` (written once) | the receiver's ack passes its end, the owner commits, or the move ends |

`<hash>` is the first 16 bytes of SHA-256 over `sender \n recipient \n session`, in hex, so the one marker, feed head or
refusal between two nodes about a session keeps its name and is rewritten in place (the data source keeps the server
copy for its change tag); a `move` record hashes the move id in the session's place, so each node has one record per
move, rewritten with each step it sends. Moving added kinds, not record types or fields: nothing new needs deploying
to CloudKit production. Budgets: a request payload is at most 16 KiB (`NodeCloudMessage.requestByteBudget`: enough
for a long prompt; a longer command is refused at once as `tooLong` and never written), a transfer payload at most
900,000 bytes (chunks are §6's Nearby-sized ones, well under it; live states are fitted as for Nearby; a move chunk
is sized to stay under it, §9); one upload
batch carries at most about 1 MB of payload.

**On demand only.** `TranscriptTransfer` is in SyncEngine's `Configuration.excludedZoneIDs` (`SyncEngineNodeCloud`), so
no sync, start, push or routine fetch on any node downloads it. The only fetch is `SyncEngineNodeCloud.fetchTransfers()`
(`fetchZoneChanges(in:)`), and `NodeLink` calls it only from `fetchTransfersIfNeeded()`, which does nothing unless
this node has a follow open through iCloud (a view has the remote session open and its route is iCloud) or is
receiving a move's bytes through iCloud (`needsTransfers`): when a feed head addressed to it for such a follow
changes, every 30 s while one is open (fallback), and every cloud round (3 s) while a move's bytes are due. One fetch
runs at a time; a request meanwhile runs one more after it. iCloud holds chunks only
in transit: the owner deletes them as they're acknowledged. Each launch's first transfer fetch reads the whole zone
(the start's full sync resets SyncEngine's on-demand tokens); records addressed to other nodes are ignored.

**Follower.** The marker is written when the follow starts or moves to iCloud, when the cursor moves (the ack, after
lines are added), and otherwise at most every 60 s (`cloudHeartbeat`); stopping deletes it. A fetch delivers records in
no particular order, so chunks are applied in line order and one that starts past the mirror is held until the lines
before it arrive. The newest live state record (by `updatedAt`) wins. A command's result settles it (and deletes the
command record); no answer within 60 s (`cloudCommandTimeout`) shows as no answer.

**Owner.** A follow through iCloud lives 180 s (`cloudLifetime`) after its marker's `sentAt`; its feed starts with
about 1 MB of backfill (`cloudBackfillBytes`) instead of 4 MB and reads new lines every 2 s (`cloudPoll`), so a busy
session writes a few records per send rather than one per line. Each chunk is a new transfer record, and the feed head
is rewritten after it. The feed restarts only when the cursor is past what was written or no chunk record still covers
it (a follower that hasn't fetched yet is just behind). Live states go the same way, one record at a time. The
acceptance rules for commands (§7) are unchanged.

**Timing.** Writes and deletes are sent with `SyncEngine.sync()` rather than waiting for its 30 s batch, at most once
every 2 s (`cloudSendInterval`). Pushes trigger CKSyncEngine fetches of `NodeRequests` on the other nodes; since a
push can be missed, and CloudKit never pushes between two instances on one Mac, every node also fetches `NodeRequests`
directly every 30 s (`cloudRequestPoll`), and every 3 s (`cloudActivePoll`) while it follows, serves or awaits a
command's answer or takes part in a move through iCloud.

**Cleanup.** Anything of its own a node fetches that it no longer tracks (an earlier launch's, a lost delete) is
deleted; so are anyone's records older than a day (`cloudStaleAge`), and transfer records addressed to a follower that
no longer follows that session once they're older than 180 s (a chunk of a move this node is receiving is never such a
leftover). A node's own `move` records go once that move ended on it and they're older than 180 s (`sweepMoveRecords`),
so the other node has had time to read the last step. Turning sharing off ends the follows served through
iCloud and deletes every record the node holds (SyncEngine keeps the deletes on disk and sends them with the next sync,
even after a relaunch). A node that quits without stopping leaves its transfer records until a follower's cleanup or
the one-day limit removes them.

**Forgetting a node.** Settings ▸ Other Macs ▸ Forget This Mac… (`NodeLink.forget(nodeID:)`, only for a listed node
that isn't connected, never this node) drops it from the listing and `RemoteNodes.json`, ends follows of its sessions
and, while this node's iCloud side has started, deletes that node's one `NodeSnapshots` record and nothing else (the
same `NodeCloudTransport.retire(nodeID:)` as for a previous id, §9 Node ids); other nodes then stop listing it as for any
deleted record. It's listed again once it publishes again (with iCloud off here, also if its record is fetched later).

## 9. Moving a session to another node (QuadNode's own protocol)

A node following a session (§6) can **move** it to itself: the whole transcript is copied into its own
`~/.claude/projects` under the **same session id**, and it continues there as a hosted session (`--resume`). The node
it came from never continues it again until it's moved back. **Reclaim** is the same protocol started by the node that
gave it up: the owner is whoever holds the session now. Code: `QuadModels/Nodes/` (`SessionMove`, `SessionMoveChunk`
(+`Sizing`), `SessionMoveOffer`, `SessionLiveState.move`), `QuadLink` (`NodeLink+Move` (dispatch, mark queue, ticker),
owner `+MoveEligibility`, `+MoveOwner`, `+MoveSending`, `+MoveHandOver`; receiver `+MoveReceiver`, `+MoveReceiving`,
`+MoveInstall`; `+MoveCloud`; `Move/SessionMoveSeams` (the app's side), `Move/MoveSettings`), `QuadGuardCore`
(`MovedMark`, `GuardStore+Moved`), `QuadSessions/Move/` (`TranscriptSnapshot`, `MovedTranscriptPart`,
`MovedTranscriptWriter`, `TranscriptHash`) and QuadUI `Move/` (`Workspace+MoveOwner`, `+MoveMarks`, `+MovedAway`,
`+MoveRequest`, `+MoveDestination`, `+MoveReceiver`, `MoveSessionSheet`).

Values are encoded like §6's (`NodeSnapshot.encoder()`, tolerant decoding). Over Nearby each has its own message kind
with a `version` (1; other versions are ignored); through iCloud they're records (§8):

| message | carries | from → to |
| --- | --- | --- |
| `quadnode.move` (`SessionMoveMessage`) | `SessionMove {moveID, senderNodeID, recipientNodeID, sessionID, sentAt, step}` | either way |
| `quadnode.moveChunk` (`SessionMoveChunkMessage`) | `SessionMoveChunk {moveID, offset, totalSize, payload}` | owner → receiver |

`sessionID` is the owner's `NodeSession.id`. Steps: `prepare {existingSize?}`, `offer {SessionMoveOffer}`,
`start {existing?: {size, sha256}}`, `ack {offset}`, `received {sha256}`, `commit`, `installed`, `abort {reason}`; any
other step decodes as unknown and is ignored. A chunk's `payload` is its raw bytes zlib-compressed (as §6's), empty
when there are none; `offset` past `totalSize` doesn't decode. Hashes are SHA-256 in lowercase hex. A move keeps the
route its `prepare` took (Nearby or iCloud, `NodeLink.route(to:)`); every answer goes back the way the step came. Every
step is idempotent by `moveID`: a repeated one is ignored or answered again, and a move a node called off answers a
later `start`, `ack`, `received` or `installed` with its `abort` reason.

**Bytes, not lines.** The §6 mirror can't be the source (4 MB backfill, lines over 256 KiB shrunk, pruned), so a
move copies the owner's file byte for byte. The owner takes a snapshot (`TranscriptSnapshot`): `[0, size)` ending
just past the last newline (a line still being written isn't part of it), its SHA-256, and the file's size, device
and inode. The sibling `<session id>/` folder (subagents, spilled tool outputs) stays on the owner.

**Eligibility (owner).** The live state's `move` (§7) and every check below use the same rules. The link's own, in
order: control from other Macs allowed (`SessionMoveText.controlOff`); the requester has a live served follow of the
session (`notFollowing`); no other move or takeover of it under way (`busy`; a move and a takeover share
`control.takingOver`); the bytes to send fit the route's cap (below). Then the app's (`Workspace.moveAvailability`):
a published `claude` session not given up here (else no `move` at all); the session guard installed
(`MoveSessionText.guardOff`) with the app's own helper (`GuardInstaller.isHelperCurrent`: the installed copy's SHA-256
equals the bundled one's; `guardOutdated`), so every process on the owner refuses the session's prompts once it's
marked; then, for a session hosted in QuadNode there, no turn running, no approval pending and no prompt sending (a
hosted session whose process isn't running is available); otherwise Continue in QuadNode's rules (`TakeOverBlocker`,
§4): available when nothing blocks or nothing runs it (`notOwnedElsewhere`), blocked with the blocker's message
(working, waiting, guard not active in that app, just finished…), no `move` for history-only sessions or ones open on
another Mac. The availability reads observed state only, so the live-state watch (§7) sends a new state when it
changes. A pending mark (this move's own) blocks nothing.

**Handshake.**

1. The receiver sends `prepare`, with the size of its own copy of the transcript if it has one (a reclaim, or a
   session moving back). The owner answers `offer`: availability (with the link's blockers and the cap for what would
   be sent), the transcript's size, the branch and uncommitted state of its working copy (one `git status
   --porcelain=v2 --branch`, `GitWorkingCopy.status(at:)`: clean, dirty with a count, or unknown), its working
   directory and project root, and when a size was named the SHA-256 of its first that many bytes
   (`prefixSHA256`). Nothing is marked. The receiver shows an offer whose prefix hash doesn't match its copy as
   blocked ("A different copy of this session exists on this Mac.").
2. The user confirms in the sheet. The receiver opens its temporary file and sends `start` with its copy's size and
   hash, if any.
3. The owner writes its moved mark as **pending** first (size 0), so the guard refuses prompts from then on; then
   checks the link's and the app's rules again, takes the snapshot, checks that its first `existing.size` bytes hash
   to the receiver's copy (else `abort` "different copy"), checks the cap, rewrites the pending mark with the
   snapshot's size and sends the bytes after the receiver's copy. Hosted-session commands from other Macs (§7) are
   rejected `busy` while the session is moving out.
4. The receiver writes each chunk that continues what it has and acks the offset written (not the last chunk:
   `received` follows at once). After the last byte it sends `received` with the SHA-256 of its whole file (its copy
   plus what arrived).
5. The owner checks the hash equals the snapshot's (else `abort`, "didn't match") and that the transcript hasn't
   changed since the snapshot (another size, device or inode; else `abort`, "changed"). Then it writes the mark
   **committed**, stops and closes its own hosted session of it if any, deletes its chunk records and sends `commit`
   (again for a repeated `received`).
6. The receiver installs the transcript (below), clears any moved mark it has for the session (a reclaim) and sends
   `installed` (again for a repeated `commit`). The owner writes the mark **moved** and stops publishing the session
   (`publishableSessions` leaves it out of the snapshot). The receiver lists it, selects it and resumes it in a new
   hosted session. If that `--resume` fails, the session still lives on the receiver: the error shows as any
   Resume's does and Resume Here retries; nothing is rolled back.

`abort` from either side ends the move on the other, except on a receiver that has begun installing. The owner accepts
it until `installed` (so an install failure clears even a committed mark) and clears its mark when a move ends any way
but moved.

**Sizes and caps.** A chunk carries up to 256 KiB raw over Nearby (`SessionMoveChunk.nearbyRawBytes`; its message fits
a frame even incompressible). Through iCloud it starts at 512 KiB raw, halved until the encoded chunk is under
900,000 bytes (`cloudPayloadLimit`, below CloudKit's 1 MB record limit). An empty chunk is valid when nothing is new
(the receiver's copy is already the whole snapshot). A move carries at most 1 GB over Nearby and 256 MB through iCloud
(`MoveSettings.nearbyCap`, `cloudCap`; counted after the receiver's copy); over the iCloud cap the offer says "This
session is too large to move through iCloud. Connect both Macs to the same network." The sheet warns from 25 MB
through iCloud (on the offer's full size, also for a reclaim that sends less).

**Windows.** The owner sends at most 8 MB beyond the receiver's acked offset over Nearby (`nearbyWindow`), and keeps at
most 8 chunk records in iCloud (`cloudWindow`); each ack moves the window. Over Nearby a chunk starting past what the
receiver has is answered with an ack of where it stands, and an ack behind what was sent makes the owner send again
from there (a lost chunk). Through iCloud chunk records arrive in any order: the receiver holds one starting past what
it has until the bytes before it arrive, and fetches the transfer zone every cloud round while bytes are due (§8).

**Leases and timeouts** (`MoveSettings`, checked every second while a move is under way). The owner's pending mark is
a 2 min lease (`lease`): renewed by acks (rewritten at most every 30 s); without one for 2 min the owner calls the move
off, clears the mark and deletes its chunk records. A committed move has no lease. The receiver calls a move off when
it makes no progress (no offer while preparing, no bytes while transferring) for 60 s over Nearby or 3 min through
iCloud (`stallTimeout`, `cloudStallTimeout`): "The move stopped. Nothing changed on either Mac." Once every byte is
verified it waits for `commit`, re-sending `received` at those intervals, for up to 24 h (`commitWait`), then gives up.
Moves live in memory: an owner relaunched mid-move ignores the move's later steps, and so does a relaunched receiver.

**The receiver's writes** (the fourth exception to "never write under `~/.claude`"; only after the user confirmed).
The bytes go to `<node folder>/Moves/<moveID>.part` (`MovedTranscriptPart`, which hashes the existing copy plus the
new bytes). Installing (`MovedTranscriptWriter`):
- **New transcript**: `<projects>/<encoded folder>/<session id>.jsonl`, the folder encoded as the CLI does
  (`ProjectFolder.encodedName`: every character outside `[A-Za-z0-9]` becomes `-`), moved there with
  `renamex_np(RENAME_EXCL)`, so an existing file is never replaced ("A different copy of this session exists on this
  Mac."); across volumes (`EXDEV`) it's first copied with `O_EXCL` to a dotted `.<session id>.partial` beside it, then
  renamed the same way. `SessionMetadata.movedIn {fromNodeID, fromNodeName, workingDirectory}` (organizer.json)
  records where it continues; listing and opening use its `workingDirectory` over the transcript's `cwd`.
- **Existing copy** (reclaim, moving back): the new bytes are appended (`O_APPEND`, never created) only after the
  file's size and SHA-256 are checked again; a write that fails part-way is truncated back to that size.
- Nothing else under `~/.claude` is written. No CLI `relocated` line is added. Verified with claude CLI 2.1.332
  (2026-12-07, Haiku): a transcript whose lines carry `cwd` of a folder that doesn't exist on this Mac, placed under
  the projects folder of another folder, resumes with `claude --resume <id>` run from that folder; the answer used the
  earlier turns, and the new lines were appended to the same file with the new folder as their `cwd`.

**The receiver's folder** (`Workspace+MoveDestination`). Its own copy's folder when it has one (only appended to);
else this Mac's checkout of the same repository by git remote (`ProjectIdentity`, among checkouts with a listed
session), plus the session's subfolder relative to the owner's `projectRoot` when that exists here, else the checkout
root; else none ("There's no checkout of ‹project› on this Mac…", or the project isn't a git repository with a
remote), and Choose Folder… accepts only a folder whose repository has the same identity. The sheet warns before Move
when the branches differ (the owner's from the offer; this Mac's from `<gitdir>/HEAD`, `GitHead`, no subprocess), the
owner has uncommitted changes (or couldn't tell), the folder path differs, tool outputs stay on the other Mac, and for
a large transfer through iCloud.

**After the move (owner).** The moved mark (`<guard dir>/moved/<sessionId>.json`, §4) is the owner's record: pending →
committed → moved. A session whose mark is committed or moved is given up: no Continue, Resume, Fork, Delete or
takeover, not followable, and its row shows "Moved to ‹Mac›" with Reclaim… in the transcript. Where the Mac it moved
to lists it, that Mac's row replaces the local one (the §6 local-hides-remote rule reversed, keyed on the mark's node
id), and Reclaim is that row's Move to this Mac…. A prompt in any app on the owner is refused with the mark's reason
(§4). `NodeSession.movedTo {nodeID, nodeName}` exists on the wire but isn't sent: leaving the session out of the
snapshot works with older nodes too.

**Launch.** No move survives a relaunch, so the owner clears every **pending** mark at launch (`enableMoves`). A
**committed** mark is kept and treated as given up (the receiver may have installed it; clearing could let both Macs
continue it); it becomes **moved** once the Mac it names lists the session. If the owner crashed after committing and
`commit` never reached the receiver, the receiver re-sends `received` (ignored) for 24 h and fails, and the session
stays given up on the owner with nothing to reclaim: there's deliberately no local unblock yet, and this needs a later
decision (a check against the receiver's snapshot, or a manual release). The receiver deletes `<node folder>/Moves/*.part`
(and nothing else) once, at the link's first start. Two instances on one Mac share the guard folder, so starting one
clears the other's pending marks; don't start one mid-move.

**Older nodes.** An owner that predates moving sends no `move` in its live state, so no Move button appears. Over
Nearby a node that predates the kinds hasn't registered them: decoding fails, Nearby emits an error event and the
connection stays open (an older QuadNode keeps it in `lastError`, shown only if its transport later stops by itself).
Through iCloud an older node's `NodeCloudMessage(record:)` returns nil for the unknown kinds, so it skips those records
and never sweeps them.
