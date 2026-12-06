# QuadNode

Native SwiftUI macOS app that drives the `claude` CLI (stream-json + control protocol) with its own UI:
browse/resume/fork sessions, read-only live view of sessions owned by other processes, hosted sessions with streaming output,
tool-call and diff display, custom approval UI. iOS/iPadOS later as remote clients, so everything that
doesn't need `Process` or the filesystem stays platform-agnostic.

Formats and protocol, verified against real data: **`docs/protocol.md`** — read it before touching models or the driver.

## Build & Run

```sh
xcodegen generate                       # after adding/removing files or editing project.yml
xcodebuild -project QuadNode.xcodeproj -scheme QuadNode -destination 'platform=macOS' -derivedDataPath build -allowProvisioningUpdates build
open build/Build/Products/Debug/QuadNode.app

cd Packages/QuadKit && swift test       # QuadModelsTests (Swift Testing)
```

- The built app lands in `build/Build/Products/Debug/QuadNode.app` (with `-derivedDataPath build`; otherwise in DerivedData).
- `QuadNode.xcodeproj` is generated; edit `project.yml`, never the project.
- Version/build: `Version.xcconfig` (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`), the project-level config file.
- `RealTranscriptTests` decodes recent transcripts from `~/.claude/projects` (read-only) and skips itself if fewer than 3 exist.
- Sharing with other Macs needs the signed app (iCloud container and push (`com.apple.developer.aps-environment`, for CKSyncEngine's change notifications) entitlements in `QuadNode/QuadNode.entitlements`; Bonjour keys in `QuadNode/Info.plist`). To check it on one Mac, launch a second instance with its own node id: `open -n build/Build/Products/Debug/QuadNode.app --env QUADNODE_NODE_DIRECTORY=<temp dir> --args -nearby.network.installationID $(uuidgen)` (that instance keeps SyncEngine's files in `<temp dir>/SyncEngine`; both share the app's defaults).
- The iCloud side saves record type `NodeSnapshot` (fields `nodeID`, `updatedAt`, `snapshot` bytes) in zone `NodeSnapshots` of the private database; development builds create the schema on first save, and it must be deployed to production in the CloudKit console before a release build can save it.
- Live CLI tests (`LiveCLITests`, `LiveAlwaysAllowTests`) are skipped unless you run `QUADNODE_LIVE_TESTS=1 swift test` with a signed-in `claude` CLI; they spend a few Haiku tokens.
- Spawning `claude` from inside a Claude session inherits `CLAUDE_CODE_*`/`ANTHROPIC_*` env vars that break auth; probe with `env -i HOME="$HOME" USER="$USER" LOGNAME="$LOGNAME" PATH="$HOME/.local/bin:/usr/bin:/bin" claude … </dev/null` (without `USER` it answers "Not logged in"; without `</dev/null`, `-p` waits 3 s for stdin).

## Nomenclature

Use these words in code, comments, docs and UI; don't use "thread", "conversation", "run"/"runs" or "chat" for these concepts
(the CLI's own wire names stay as they are).

| Term | Meaning |
| --- | --- |
| Session | One conversation with the agent: one transcript, one session id (the CLI's word). A **hosted session** (`HostedSession`) is one running in QuadNode. |
| Turn | One user prompt plus the agent's whole response to it. |
| Process | A running CLI instance that has a session open (pid, owner app). |
| Subagent | An agent spawned by a session within a turn. |
| Fork | A new session started from another session's history. |
| Project / Branch | The repo/folder a session ran in, and its git branch. |
| Transcript | The session's on-disk JSONL record (and its rendered history: `Transcript`, `TranscriptFold`, `TranscriptView`). |
| Node | One Mac running QuadNode. A **node snapshot** (`NodeSnapshot`) is everything a node publishes at a moment: itself, its projects, its sessions with status. Don't use "peer", "device" or "machine" in type names for this. |

## Module map (`Packages/QuadKit`)

| Target | Platforms | Owns |
| --- | --- | --- |
| `QuadModels` | mac + iOS | Pure Codable/Sendable types. `JSONValue`, `JSONLines`; `APIMessage`/`ContentBlock` (shared by disk + stream); `TranscriptEntry` (on-disk JSONL); `StreamMessage` + `StreamPartial`/`PartialEvent` (stream-json stdout); `ControlRequest`/`ControlResponse`, `PermissionRequest`/`PermissionDecision`, `StdinMessage` (stdin); `SessionGuard` (guard reasons, helper name, hook events); display model `Transcript`/`TranscriptItem` (`Transcript.activePath`, `ChainGraph`)/`ToolUse`/`ToolResult`/`ToolPayload`/`FileEdit`/`TextDiff`; `LiveSessionRecord`. `Nodes/`: the portable wire model other Macs read (`NodeSnapshot`, `NodeInfo`, `NodeProject`, `NodeSession`, `NodePower`, `ProjectIdentity`; one shared encoder, tolerant decode), and following a transcript (docs/protocol.md §6): `TranscriptFollow` (marker: cursor, heartbeat/ack, stop), `TranscriptChunk` (zlib-compressed raw lines), `TranscriptUnavailable`, `TranscriptLine.fitted` (shrinks an oversized line's long strings, still valid JSON); and control (§7): `SessionLiveState` (can control or `SessionControlReason`, turn running, pending approvals as raw requests; `truncatingStrings`), `SessionCommand` (prompt / decision / interrupt / unknown; no input travels with an allow), `SessionCommandResult` (done / rejected + reason). |
| `QuadSessions` | mac (+ protocol on iOS) | `SessionStore` protocol, `SessionSummary`, `ProjectFolder`; `LocalSessionStore` (macOS) reads `~/.claude/projects` and `~/.claude/sessions`. `Organizer/`: `RepoResolver`/`ProjectKey`, `SessionTree`, `SessionMetadataStore` (organizer.json in Application Support), `SmartCollection`/`SessionFilter`, `SessionBoard`/`SessionBoardStatus`/`SessionActivity`. `Nodes/`: `NodeIdentityStore` (node.json in Application Support), building a `NodeSnapshot` from local sessions; `ProjectIdentityResolver`/`GitRemote` (cross-Mac project identity from `.git/config`, no git subprocess). `Status/`: `SessionPhase`, `SessionProcessStatus` (owner, current tools, subagents, background tasks, child processes, `canTakeOver`), `SessionStatusRules`, `SessionStatusMonitor` + `ProcessInspector` (macOS; registry + transcript tail + libproc, docs/protocol.md §5). `Follow/`: `TranscriptLineReader` (macOS; numbered raw lines by cursor or ~4 MB backfill, on `TranscriptTail.readLines`) for serving followers. |
| `QuadDriver` | macOS only | `CLIConfiguration` (flags), `CLIDriver` actor: `Process`, stdout → `StreamMessage`, stdin ← `StdinMessage`, permission replies, interrupt. `GuardInstaller`: copies the helper and edits `~/.claude/settings.json` hooks in place (`HookSettingsEditor`). |
| `QuadUI` | mac + iOS | Shared SwiftUI views. `Workspace` (stored sessions, `hostedSessions`, selection). `HostedSession/`: `HostedSession` (a session running in QuadNode: owns its `SessionBackend`; `+Control`: `ControllableSession` for other Macs, `send(text:)` leaves the draft alone), `HostedSessionScreen`, composer (`PromptComposer`, shared with remote control). `Transcript/`: `TranscriptFold` (stream + history → `TranscriptRow`s), `TranscriptView` + rows, `TranscriptModel`/`TranscriptScreen` (stored sessions; `TranscriptModel+Remote`: a remote session from the link's mirror, `remoteDisplay`). `Remote/`: `RemoteTranscriptScreen` (followed transcript + banner: loading, live, saved copy, not available; no copy and unreachable falls back to `RemoteSessionScreen`, the status form), `RemoteControlBar`/`RemoteControlPanel` (while live: `ApprovalCard` in Allow/Deny-only mode + `PromptComposer`, or one line why it's follow-only; `RemoteControlText`). Settings: `AllowControlFromOtherMacsSetting` (off by default; `NodeLink.applyControlSetting`). `Markdown/`: block Markdown for agent text (`MarkdownParser` → `MarkdownView`: headings, lists, tables, code). `Dock/`: `DockConstellation` (which sessions the Dock tile shows), `ConstellationIcon`, `DockTileController` (macOS, live `NSDockTile`). `TranscriptModes/`: `TranscriptMode` views (Full, Compact, Messages Only, Turn Outline, Changes, Timeline) and their derivations; default in Settings, per-session override in organizer.json. |
| `QuadLink` | mac + iOS | Sharing with the user's other Macs over the local network (Nearby, service `quadnode`) and iCloud. `NodeLink` (`@MainActor @Observable`): publishes this node's `NodeSnapshot` over Nearby (only on change, at most every 1.5 s, and to a node that just connected) and to iCloud (only on change, at most every 5 min, and once 30 s after the iCloud side starts; other nodes' records come by push or when the app comes to the front, and the `NodeSnapshots` zone's changes are also fetched straight from the server every 5 min (SyncEngine's `fetchZoneChanges(in:)`; this also finds a node that first appears while running), since CloudKit never pushes between two instances on one Mac and CKSyncEngine's `fetchChanges()` doesn't reach the server without a push), and keeps the newest `RemoteNode` per node id from either (`.nearby`/`.cloud`; Nearby wins while connected; a cloud snapshot is never connected, `receivedAt` = when it was published). `Key/`: the shared key, HKDF over the CloudKit user record name of `iCloud.com.standalone.QuadNode`, cached in the Keychain; the record name is never sent, logged or stored. `Transport/`: `NodeLinkTransport` (the test seam over `NearbySession`), `NodeSnapshotMessage`. `Cloud/`: `NodeCloudTransport` (the test seam), `NodeCloudRecord` (one record per node, private database only), `SyncEngineNodeCloud` + `NodeCloudDataSource` (SyncEngine/CKSyncEngine; refetches every record on each start; stopping turns SyncEngine off with `setEnabled(false)`). `Power/` + `NodeLink+Power`: while sharing is on, `NodeKeepAwake` holds an idle-system-sleep assertion (`ProcessActivitySleepAssertion`, not display sleep) only on AC power, read by `MacPowerMonitor` (macOS: IOKit power source polled every 30 s, `NSWorkspace` will-sleep/did-wake); `NodeLink.power` goes into the snapshot as `NodePower` (source, kept awake, `asleepSince`), and going to sleep or waking publishes at once over both paths (`publishNow`). Following (docs/protocol.md §6): `NodeLink+Routing` (`route(to:)`, the one "how do I reach node X" seam: Nearby if connected, else unreachable; follows and commands use it; iCloud plugs in here), `+Following` (`startFollowing`/`stopFollowing`, `followedTranscripts`, heartbeat, acks, gaps), `+Serving`/`+Feed` (owner: `transcriptLocator` from the app, one feed per follower, 90 s lifetime, resend on a lost chunk), `Follow/TranscriptMirror` (`<node folder>/TranscriptMirrors`, pruned after 30 days), `Transport/TranscriptFollowMessages` (`quadnode.follow`, `quadnode.transcript`, `quadnode.transcriptUnavailable`) and `TranscriptChunk+Fitting` (256 KiB lines, chunks inside the frame budget). Control (docs/protocol.md §7): `Follow/ControllableSession` (the app's hosted session as the link sees it; `SentCommand`, `OwnerControl`), `+LiveState` (owner: `controllableSession` from the app, `allowsRemoteControl`, an `Observations` watch sending each follower's live state on change only), `+Control` (owner: the acceptance rules, 256 recent results for repeats), `+Commands` (follower: `liveStates`, `sendCommand` → `sentCommands`, 15 s no-answer), `Transport/SessionControlMessages` (`quadnode.liveState`, `quadnode.command`, `quadnode.commandResult`) and `SessionLiveState+Fitting`. Off unless "Share with my other Macs" is on in Settings. |
| `QuadGuardCore` | macOS | Session guard logic (docs/protocol.md §4): `GuardEngine`, `GuardStore`, `OwnerLocator`, `GuardCommand`, `StaleBranchRepair` (dead-end checkpoint, also used by QuadUI). |
| `QuadGuard` | macOS | Thin `main` of the `quadnode-guard` hook helper (also built by the app's `quadnode-guard` tool target and embedded in `Contents/Helpers`). |
| `QuadModelsTests` | — | Swift Testing; fixtures in `Tests/QuadModelsTests/Fixtures` (`*-probe*` live captures, `*-synthesized` built from the CLI schema). |

App target `QuadNode/`: `QuadNodeApp`, `MainScreen` (NavigationSplitView), `AppIcon.icon` (Icon Composer bundle; source SVGs in its `Assets/`). Keep it thin; logic goes in QuadKit.

## Rules

- Decoding is tolerant: unknown `type`s/subtypes and unknown fields never throw; keep raw `JSONValue` for anything unmodeled.
- Never modify anything under `~/.claude` (transcripts, sessions). Never read `~/.claude/sessions/*.key`.
  The three exceptions: the Settings toggle installing the session guard's hooks into `~/.claude/settings.json`
  (`GuardInstaller`); `StaleBranchRepair` appending one `last-prompt` line to a session transcript that ends in a
  refused prompt's dead end (docs/protocol.md §4; from the guard's SessionStart/SessionEnd hooks and before QuadNode resumes) — append-only (`O_APPEND`, one complete line in one `write()`),
  only when the dead end is positively detected, never touching other bytes or files; and Delete Session…
  (`LocalSessionStore.delete`), which after the user confirms moves one session's transcript and its sibling
  `<session id>/` folder to the Trash — never unlinking, never while a live process record names the session, never
  touching other files. Tests and manual checks use a temp settings file or a project's `.claude/settings.local.json`,
  temp transcripts, and never the real Trash.
- "Hidden" is QuadNode's own per-session flag (`SessionMetadata.isHidden`, organizer.json); "archived" always means
  the desktop app's flag, which QuadNode only reads. Don't call the QuadNode flag "archive" in code or UI.
- Never use the "Claude Code" name or branding in UI strings, the app name or icons. "claude CLI" in code/comments is fine.
- Use Ben's frameworks before hand-rolling: Suite, SharedSettings (preferences), Chronicle (error reporting), CrossPlatformKit. Add a dependency only when code calls it.
- async/await only (no Combine/GCD); `@Observable`, not `ObservableObject`; Swift Testing, not XCTest.
- Files ~100 lines max, split by functionality. Avoid multi-line function declarations.
- Indent code inside `#if`/`#else`/`#endif` one extra tab; directive lines stay at the surrounding level.
- SwiftUI: no computed properties returning views (make subview types); full-screen views are `…Screen`; no hard-coded layout dimensions.
- Simplicity: no speculative abstraction.
- Workers don't commit or push.
