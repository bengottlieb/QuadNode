# QuadNode code audit

December 1, 2026. Reviewed the working tree based on `a0efddd`, including its uncommitted and untracked code. Scope covered 314 first-party Swift files (18,045 lines), the test CLI script, test fixtures, the package manifest, app and helper targets, and shared build configuration. Findings below cite the implementation as reviewed.

## High-priority fixes · December 1, 2026

The numbered sections below preserve the original audit. The working tree now addresses the 16 high-priority findings.

| Findings | Changed behavior | Verification |
| --- | --- | --- |
| §6.2, §6.5 | Each approval opens with its own command and editor state. All three OpenAI history routes honor message display instructions. | Queued Bash approvals in a hosted SwiftUI view and moderated replies through the current and legacy history APIs. |
| §5.2, §5.3 | Every live owner must qualify for takeover. The guard remembers a foreign turn seen at Stop until the process reloads or the user explicitly resends. | Multiple owners with different activity and guard states, repeated Stop events and subsequent prompts. |
| §3.3, §5.1, §5.5 | Repairs validate the open transcript before appending. History follows a repaired checkpoint and retains parallel tool calls and their results. | Eight concurrent repairs, file changes and replacements, and a repaired fixture read through the production transcript model. |
| §3.1, §3.2, §3.4, §5.14 | Send waits for startup and preserves drafts on write failure. Resume reserves the session and rechecks ownership. Recovery waits for process exit and stops on a repair failure. | Suspended startup, failed stdin, overlapping resume, an owner appearing during history loading, delayed termination and failed repair. |
| §3.5, §5.4, §6.1 | Guard installation distinguishes a missing settings file from an unreadable one, detects concurrent edits and preserves private backup permissions. | Temporary settings files, concurrent installers and external writers. An unreadable original and its existing backup both survived an attempted install. |
| §4.1 | QuadUI builds at its declared iOS 26 minimum. A pull-request workflow builds the shared target for iOS Simulator. | Local generic iOS Simulator build. |
| §7.1 | Session listing decodes only the fields it needs for summaries and bounds the work of formatting long prompt previews. | The final cold-list test loaded 707 sessions in 1.19 seconds. Eight summary fields matched for all 705 transcripts that remained unchanged during comparison. |

The final package run passed 347 tests and skipped five opt-in live or diagnostic tests. The macOS app built in Debug and Release, and QuadUI built for generic iOS Simulator.

Transcript repair uses an advisory lock, a final file identity and size check, and one append. An external CLI that ignores the lock can still append between the check and the write.

## 1. Executive summary

1. **High · §6.2** An edited approval command can carry into the next queued request. [HostedSessionScreen.swift:19](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSessionScreen.swift#L19)
2. **High · §6.5** OpenAI history displays original text marked for hiding or blocking. [CodexHistoryItem.swift:24](Packages/QuadKit/Sources/QuadSessions/Codex/CodexHistoryItem.swift#L24)
3. **High · §5.4** A settings read failure can replace the user’s entire settings file. [GuardInstaller.swift:62](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L62)
4. **High · §5.2** Takeover checks one owner when several processes hold the session. [SessionStatusMonitor.swift:42](Packages/QuadKit/Sources/QuadSessions/Status/SessionStatusMonitor.swift#L42)
5. **High · §5.3** Stop can mark another process’s work as already seen. [GuardEngine.swift:28](Packages/QuadKit/Sources/QuadGuardCore/GuardEngine.swift#L28)
6. **High · §5.1** The transcript reader ignores the guard’s repaired checkpoint. [TranscriptEntry.swift:68](Packages/QuadKit/Sources/QuadModels/Transcript/TranscriptEntry.swift#L68)
7. **High · §3.3** Repair can append a checkpoint computed from an obsolete file. [StaleBranchRepair.swift:22](Packages/QuadKit/Sources/QuadGuardCore/StaleBranchRepair.swift#L22)
8. **High · §3.1** Stopping or sending during CLI startup races the launch. [HostedSession.swift:43](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSession.swift#L43)
9. **High · §4.1** The shared UI fails to compile at its declared iOS minimum. [Package.swift:7](Packages/QuadKit/Package.swift#L7)
10. **High · §7.1** A cold session list exceeds its two-second budget. [SessionListing.swift:26](Packages/QuadKit/Sources/QuadSessions/SessionListing.swift#L26)

## 2. Quick wins

### 2.1 Project instructions name the wrong CLI and history directory

**Low.** The Codex-facing instructions describe Claude’s stream protocol, signed-in test command and transcript store as Codex facilities. A contributor following the probe or debugging the guard starts with the wrong binary or data directory. Document each provider’s actual role once and point both instruction files there. [AGENTS.md:3](AGENTS.md#L3) · [CLAUDE.md:3](CLAUDE.md#L3) · [CLILocator.swift:17](Packages/QuadKit/Sources/QuadDriver/CLILocator.swift#L17) · [CodexHistoryClient.swift:15](Packages/QuadKit/Sources/QuadSessions/Codex/CodexHistoryClient.swift#L15)

## 3. Concurrency and lifecycle

### 3.1 Stopping or sending during CLI startup races the launch

**High.** The composer becomes ready before executable and environment discovery finishes. An immediate Send clears the draft while stdin is absent. Closing the session in the same interval finishes the stream, yet the suspended launch can still create a process. Track a cancellable starting state, enable Send after success and retain the draft when the write fails. [HostedSession.swift:43](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSession.swift#L43) · [CLIDriver.swift:45](Packages/QuadKit/Sources/QuadDriver/CLIDriver.swift#L45) · [CLIDriver.swift:73](Packages/QuadKit/Sources/QuadDriver/CLIDriver.swift#L73)

### 3.2 Two Resume clicks can launch two writers for one session

**High.** Both requests can pass the availability check before either returns from transcript repair and loading. Each then registers a hosted session with the same resume ID. Reserve the ID before suspension and revalidate external ownership immediately before launch. [Workspace+Launch.swift:19](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Launch.swift#L19) · [Workspace+Launch.swift:26](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Launch.swift#L26) · [Workspace+Launch.swift:34](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Launch.swift#L34)

### 3.3 Repair can append a checkpoint computed from an obsolete file

**High.** The scan takes a snapshot, reopens the path for reads, then opens it again for append. A concurrent append or replacement can make the selected checkpoint stale before it becomes the newest record. Scan and validate one file identity, coordinate competing repairs and abandon the append if the observed end changes. [StaleBranchRepair.swift:22](Packages/QuadKit/Sources/QuadGuardCore/StaleBranchRepair.swift#L22) · [StaleBranchRepair.swift:27](Packages/QuadKit/Sources/QuadGuardCore/StaleBranchRepair.swift#L27) · [StaleBranchRepair.swift:39](Packages/QuadKit/Sources/QuadGuardCore/StaleBranchRepair.swift#L39)

### 3.4 Reload can start while the previous CLI is still exiting

**High.** After the grace period, stop sends SIGTERM and returns. Reload can repair and read history while the old process is still writing its exit checkpoint. Wait for confirmed termination, with a bounded failure path, before handing the session to the new process. [CLIDriver.swift:80](Packages/QuadKit/Sources/QuadDriver/CLIDriver.swift#L80) · [Workspace+Guard.swift:17](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Guard.swift#L17)

### 3.5 Installing hooks can discard a concurrent settings edit

**High.** The installer edits an earlier snapshot, backs up those same bytes, and atomically replaces the latest settings. A permission saved by another Claude instance during that interval can disappear from both copies. Coordinate the read–modify–write operation and reapply the small hook edit or report a conflict if the underlying file changes. [GuardInstaller.swift:62](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L62) · [GuardInstaller+Files.swift:25](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller+Files.swift#L25)

### 3.6 A child process can delay reporting that the CLI exited

**Medium.** The pump observes termination only after stdout and stderr reach EOF. A surviving descendant holding a pipe keeps the session running in the UI and leaves control requests waiting. Observe direct-child exit independently and allow a bounded final output drain. [CLIDriver+Output.swift:9](Packages/QuadKit/Sources/QuadDriver/CLIDriver+Output.swift#L9) · [CLIDriver+Output.swift:14](Packages/QuadKit/Sources/QuadDriver/CLIDriver+Output.swift#L14)

### 3.7 Each sidebar starts a separate watcher for one shared workspace

**Medium.** Opening another window duplicates scanning and status polling. Closing the last sidebar cancels the subscriptions even though the app and Dock controller can remain alive. Start one set of watchers per workspace for the lifetime of its consumers. [SessionSidebar.swift:69](Packages/QuadKit/Sources/QuadUI/Workspace/SessionSidebar.swift#L69) · [QuadNodeApp.swift:18](QuadNode/QuadNodeApp.swift#L18)

## 4. API availability

### 4.1 The shared UI fails to compile at its declared iOS minimum

**High.** The iOS 26 simulator build reported eight distinct failing source locations. Three use iOS 27 drag-and-drop APIs, four use the macOS link button style, and one reads a macOS-only home-directory property. Supply platform-appropriate implementations and build the supported platform in CI. [Package.swift:7](Packages/QuadKit/Package.swift#L7) · [BoardColumn.swift:38](Packages/QuadKit/Sources/QuadUI/Board/BoardColumn.swift#L38) · [SessionBoardCard.swift:43](Packages/QuadKit/Sources/QuadUI/Board/SessionBoardCard.swift#L43) · [ToolDisplay.swift:37](Packages/QuadKit/Sources/QuadUI/Tools/ToolDisplay.swift#L37) · [CollapsibleText.swift:24](Packages/QuadKit/Sources/QuadUI/Tools/CollapsibleText.swift#L24) · [DiffView.swift:30](Packages/QuadKit/Sources/QuadUI/Tools/DiffView.swift#L30) · [ChangesView.swift:61](Packages/QuadKit/Sources/QuadUI/TranscriptModes/ChangesView.swift#L61) · [TurnOutlineView.swift:38](Packages/QuadKit/Sources/QuadUI/TranscriptModes/TurnOutlineView.swift#L38)

## 5. Bugs and logic errors

### 5.1 The transcript reader ignores the guard’s repaired checkpoint

**High.** The writer emits a checkpoint with a leaf and no prompt text. The reader requires the text and falls back to the older branch. A fixture passed through both production modules returned a successful repair and still displayed the refusal. Decode the leaf independently and use the same fixture for writing and reading. [TranscriptEntry.swift:68](Packages/QuadKit/Sources/QuadModels/Transcript/TranscriptEntry.swift#L68) · [StaleBranchRepair.swift:33](Packages/QuadKit/Sources/QuadGuardCore/StaleBranchRepair.swift#L33) · [Transcript+ActivePath.swift:37](Packages/QuadKit/Sources/QuadModels/Display/Transcript+ActivePath.swift#L37)

### 5.2 Takeover checks one owner when several processes hold the session

**High.** A recently updated idle and guarded process can be selected as primary while another process is working or has no guard record. The second process is attached for display after eligibility has already been calculated. Require each live owner to satisfy the guard and quiet checks, or block takeover when its state is unknown. [SessionStatusMonitor.swift:42](Packages/QuadKit/Sources/QuadSessions/Status/SessionStatusMonitor.swift#L42) · [Workspace+TakeOver.swift:54](Packages/QuadKit/Sources/QuadUI/TakeOver/Workspace+TakeOver.swift#L54) · [TakeOverBlocker.swift:33](Packages/QuadKit/Sources/QuadUI/TakeOver/TakeOverBlocker.swift#L33)

### 5.3 Stop can mark another process’s work as already seen

**High.** If another owner writes a prompt before the current process’s Stop hook, advancing straight to the end erases the evidence used to catch an outdated session. The existing test explicitly expects the next prompt to proceed. Preserve foreign-turn evidence until reload or a deliberate override. [GuardEngine.swift:28](Packages/QuadKit/Sources/QuadGuardCore/GuardEngine.swift#L28) · [GuardEngineTests.swift:60](Packages/QuadKit/Tests/QuadGuardTests/GuardEngineTests.swift#L60)

### 5.4 A settings read failure can replace the user’s entire settings file

**High.** Installation treats every read error as an empty file. If the file is unreadable but its directory permits replacement, the installer can save hooks-only settings and an empty backup. Initialize an empty document only for a genuinely absent file and surface other read errors before writing. [GuardInstaller.swift:62](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L62) · [GuardInstaller+Files.swift:26](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller+Files.swift#L26)

### 5.5 Parallel tool calls disappear when an earlier sibling is off the active path

**High.** A forward pass discovers related response IDs only after reaching an on-path assistant entry. With two calls sharing a response ID and a parent, selecting the later call’s result omits the earlier call and result. Reproduced with two Read calls. Collect on-path response IDs before including siblings and their results. [Transcript+ActivePath.swift:23](Packages/QuadKit/Sources/QuadModels/Display/Transcript+ActivePath.swift#L23) · [Transcript+ActivePath.swift:28](Packages/QuadKit/Sources/QuadModels/Display/Transcript+ActivePath.swift#L28) · [ActivePathTests.swift:16](Packages/QuadKit/Tests/QuadSessionsTests/ActivePathTests.swift#L16)

### 5.6 The repair precheck depends on JSON key order

**Medium.** The quick scan skips every line starting with the type field, including a valid refused-prompt system entry. The same values in another field order trigger repair. Skip only known bookkeeping types and test both serializations. [StaleBranch.swift:48](Packages/QuadKit/Sources/QuadGuardCore/StaleBranch.swift#L48) · [TurnEntry.swift:76](Packages/QuadKit/Sources/QuadGuardCore/TurnEntry.swift#L76)

### 5.7 Uninstall can remove unrelated hooks or retain its own

**Medium.** A substring path match treats a different command mentioning the helper as owned. Conversely, a mixed group containing the real hook and another command survives removal. Match exact installed commands per event and edit individual hook entries while preserving their siblings. [GuardInstaller.swift:76](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L76) · [GuardInstaller+Files.swift:54](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller+Files.swift#L54)

### 5.8 Takeover can treat a missing guard binary as installed

**Medium.** Matching hook strings suffice for the installed flag. If the helper disappeared or lost execute permission, a retained owner record can still make Continue available. Validate the executable as well as hook registration and expose a repair action in Settings. [GuardInstaller.swift:52](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L52) · [Workspace+TakeOver.swift:38](Packages/QuadKit/Sources/QuadUI/TakeOver/Workspace+TakeOver.swift#L38)

### 5.9 The guard ignores genuine user prompts that start with a tag

**Medium.** A typed prompt beginning with an HTML tag is classified as bookkeeping. Two processes using the same entrypoint can then miss evidence of a foreign prompt. The sidebar also drops any candidate prompt beginning with a less-than sign. Give explicit human provenance precedence and recognize only known wrapper formats. [TurnEntry.swift:63](Packages/QuadKit/Sources/QuadGuardCore/TurnEntry.swift#L63) · [TranscriptMessage+Prompt.swift:10](Packages/QuadKit/Sources/QuadSessions/TranscriptMessage+Prompt.swift#L10)

### 5.10 Reused process IDs can mark a closed session live

**Medium.** Owner selection checks that a PID exists. Start-time validation occurs after selection in the monitor, allowing an unrelated process to block Resume or shadow a real owner. Validate process identity before ranking records, with a conservative policy for older records. [LiveSessionReader.swift:9](Packages/QuadKit/Sources/QuadSessions/LiveSessionReader.swift#L9) · [SessionStatusMonitor.swift:69](Packages/QuadKit/Sources/QuadSessions/Status/SessionStatusMonitor.swift#L69)

### 5.11 Old background agents can block an idle owner after relaunch

**Medium.** Background tasks are filtered by owner start time after subagent candidates have been assembled. An older interrupted agent without a finished marker can keep the new owner in Background Work. Apply the lifetime filter before constructing both lists. [SessionStatusRules.swift:64](Packages/QuadKit/Sources/QuadSessions/Status/SessionStatusRules.swift#L64) · [SessionStatusMonitor+Files.swift:22](Packages/QuadKit/Sources/QuadSessions/Status/SessionStatusMonitor+Files.swift#L22) · [SubagentMeta.swift:39](Packages/QuadKit/Sources/QuadSessions/Status/SubagentMeta.swift#L39)

### 5.12 Organizer changes before load can erase fields on the same session

**Medium.** A pending partial change becomes a whole default-filled record and replaces the record read from disk. A temporary-store check showed that pinning before load removed previously saved tags. Replay field-level mutations after load or delay edits until initial loading completes. [SessionMetadataStore+File.swift:23](Packages/QuadKit/Sources/QuadSessions/Organizer/SessionMetadataStore+File.swift#L23) · [SessionMetadataStore.swift:83](Packages/QuadKit/Sources/QuadSessions/Organizer/SessionMetadataStore.swift#L83)

### 5.13 The CLI locator and guard disagree with supported environment overrides

**Medium.** Interactive-shell-only installations can fail discovery because the fallback uses a separate noninteractive zsh. With a custom Claude configuration directory, the launched CLI can also read different hooks and sessions from those QuadNode inspects. Resolve executable search paths and the effective configuration directory consistently. [CLILocator.swift:19](Packages/QuadKit/Sources/QuadDriver/CLILocator.swift#L19) · [CLIEnvironment.swift:15](Packages/QuadKit/Sources/QuadDriver/CLIEnvironment.swift#L15) · [GuardInstaller.swift:32](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L32) · [LocalSessionStore.swift:13](Packages/QuadKit/Sources/QuadSessions/LocalSessionStore.swift#L13)

### 5.14 Resume proceeds after a known checkpoint repair failure

**High.** A failed checkpoint append is explicitly reported by the repair routine. The workspace discards that result and continues into resume, reload or fork, potentially opening the known stale branch. Propagate the failure and keep the draft available until the chosen history can be read safely. [Workspace+Guard.swift:39](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Guard.swift#L39) · [Workspace+Launch.swift:26](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Launch.swift#L26) · [StaleBranchRepair.swift:14](Packages/QuadKit/Sources/QuadGuardCore/StaleBranchRepair.swift#L14)

### 5.15 An unreadable projects directory looks like an empty history

**Medium.** Directory listing errors become empty arrays. Losing access during a refresh can clear already displayed sessions and report success. Distinguish a missing, never-initialized store from a failed read, and retain the last good listing on failure. [SessionListing.swift:15](Packages/QuadKit/Sources/QuadSessions/SessionListing.swift#L15) · [Workspace+Sessions.swift:18](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Sessions.swift#L18)

### 5.16 A second live owner with an unresolved ancestor can be omitted from routing

**Medium.** When a verified CLI record has a host ID but its desktop ancestor cannot be resolved, its evidence is considered only if no other ancestor resolved. One resolved owner plus a different unresolved owner can go directly to the first instance. Include the second host in the candidates and ask when it identifies a distinct possible destination. [DesktopAppResolution.swift:49](Packages/QuadKit/Sources/QuadSessions/Desktop/DesktopAppResolution.swift#L49) · [DesktopAppResolution.swift:60](Packages/QuadKit/Sources/QuadSessions/Desktop/DesktopAppResolution.swift#L60) · [DesktopAppResolution.swift:66](Packages/QuadKit/Sources/QuadSessions/Desktop/DesktopAppResolution.swift#L66)

## 6. Security and data handling

### 6.1 Guard backups can be more widely readable than the settings they copy

**High.** A temporary installation with ordinary umask 022 copied a mode-0600 settings file into a mode-0644 backup. On a traversable configuration directory this widens access to the settings, which can contain environment values. Create the backup and replacement with restrictive permissions before exposing their contents. [GuardInstaller+Files.swift:26](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller+Files.swift#L26) · [GuardInstaller+Files.swift:30](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller+Files.swift#L30)

### 6.2 An edited approval command can carry into the next queued request

**High.** The request ID is attached inside the card’s body while the editable command belongs to the surrounding card. Advancing the queue reuses that state and can submit the previous command for the new tool call. Key the card at the parent and bind every editable field to the request ID. [HostedSessionScreen.swift:19](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSessionScreen.swift#L19) · [ApprovalCard.swift:11](Packages/QuadKit/Sources/QuadUI/Approval/ApprovalCard.swift#L11) · [ApprovalCard.swift:45](Packages/QuadKit/Sources/QuadUI/Approval/ApprovalCard.swift#L45) · [ApprovalCard.swift:54](Packages/QuadKit/Sources/QuadUI/Approval/ApprovalCard.swift#L54)

### 6.3 The normal approval path skips withdrawal and duplicate checks

**Medium.** The hosted UI removes the approval and sends a raw response. The driver's dedicated response path is the one that consumes pending IDs and rejects withdrawn requests. Route approvals through that path, and retain retryable UI state if sending fails. [HostedSession.swift:76](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSession.swift#L76) · [CLIDriver+Control.swift:17](Packages/QuadKit/Sources/QuadDriver/CLIDriver+Control.swift#L17) · [CLIDriver+Output.swift:33](Packages/QuadKit/Sources/QuadDriver/CLIDriver+Output.swift#L33)

### 6.4 Converting all JSON numbers to Double changes approved tool inputs

**Medium.** An unchanged MCP request containing integer ID 9007199254740993 was encoded back as 9007199254740992. Tools that use numeric identifiers can receive a different target after approval. Preserve wire integers exactly and round-trip untouched inputs. Also make the optional integer accessor at JSONValue.swift:66 range-checked so oversized numeric fields cannot trap the viewer. [JSONValue.swift:21](Packages/QuadKit/Sources/QuadModels/JSON/JSONValue.swift#L21) · [PermissionRequest.swift:66](Packages/QuadKit/Sources/QuadModels/Control/PermissionRequest.swift#L66) · [ApprovalCard.swift:51](Packages/QuadKit/Sources/QuadUI/Approval/ApprovalCard.swift#L51)

### 6.5 OpenAI history displays original text marked for hiding or blocking

**High.** The installed app-server schema carries display instructions and replacement or block information on agent messages. The adapter renders the original text unconditionally. A harmless fixture marked for replacement produced the original text. Apply the display policy before constructing any transcript rows, including on the older history APIs. [CodexHistoryItem.swift:24](Packages/QuadKit/Sources/QuadSessions/Codex/CodexHistoryItem.swift#L24) · [CodexHistoryClient.swift:43](Packages/QuadKit/Sources/QuadSessions/Codex/CodexHistoryClient.swift#L43)

### 6.6 Registry reads follow symlinks despite the key-file boundary

**Medium.** Filtering the directory entry’s name by extension does not ensure its target is a session record. A JSON-named symlink can make the history reader open a different file, including a key. Open records without following symlinks and verify that the opened descriptor identifies a regular file. [LiveSessionReader.swift:15](Packages/QuadKit/Sources/QuadSessions/LiveSessionReader.swift#L15)

## 7. Performance

### 7.1 A cold session list exceeds its two-second budget

**High.** Listing 706 transcripts took 10.37 seconds during the suite and 7.08 seconds in isolation. Unchanged summaries are cached only for the lifetime of the store. Measure time in directory enumeration, tail parsing and decoding separately, then reuse summary work across launches or deliver results incrementally. [SessionListing.swift:26](Packages/QuadKit/Sources/QuadSessions/SessionListing.swift#L26) · [TranscriptScanner.swift:12](Packages/QuadKit/Sources/QuadSessions/TranscriptScanner.swift#L12) · [TailAndWatchTests.swift:84](Packages/QuadKit/Tests/QuadSessionsTests/TailAndWatchTests.swift#L84)

### 7.2 Dock animation cost grows with the length of the working session

**Medium.** Each main-actor frame replays every color step since animation began. An optimized benchmark of the production color calculation averaged 16.5 ms per frame at eight hours and 51.6 ms at 24 hours, before drawing. Keep the previous slot state or use a bounded-time calculation. [ConstellationNodeColors.swift:52](Packages/QuadKit/Sources/QuadUI/Dock/ConstellationNodeColors.swift#L52) · [DockTileController.swift:48](Packages/QuadKit/Sources/QuadUI/Dock/DockTileController.swift#L48)

### 7.3 Unterminated stderr bypasses the 64 KiB diagnostic limit

**Medium.** The shared line reader buffers and rescans data until it sees a newline. Long single-line diagnostics reach the driver's bounded buffer only after being accumulated in full. Drain stderr into a bounded byte buffer and split only where lines are required. [ProcessOutput.swift:36](Packages/QuadKit/Sources/QuadDriver/ProcessOutput.swift#L36) · [CLIDriver+Output.swift:42](Packages/QuadKit/Sources/QuadDriver/CLIDriver+Output.swift#L42)

### 7.4 Live transcript rebuilds can publish older snapshots and starve during continuous writes

**Medium.** Each update restarts a 250 ms debounce. Continuous traffic can postpone rendering, and cancelling a rebuild after it starts does not prevent the older fold from publishing after a newer one. Bound the delay, restrict concurrent work, and check the snapshot generation before publishing. [TranscriptModel.swift:55](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptModel.swift#L55) · [TranscriptFold+History.swift:18](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptFold+History.swift#L18)

## 8. SwiftUI and user-visible behavior

### 8.1 An open transcript misses a transition from saved to live

**Medium.** An open Claude transcript starts a tail only when its initial summary has an owner. Resuming the session elsewhere changes the banner but leaves the existing task and transcript snapshot in place. Include ownership transitions in subscription identity and refresh saved snapshots when the file changes. [TranscriptScreen.swift:55](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptScreen.swift#L55) · [TranscriptModel.swift:39](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptModel.swift#L39)

### 8.2 Archiving in Desktop can leave the Active collection and Dock stale

**Medium.** Changing a saved Desktop session’s archive metadata need not change the CLI registry or transcript. Those are the only watched directories, so the old status persists until an unrelated event. Watch the profile metadata separately and invalidate only its index. [LocalSessionStore.swift:73](Packages/QuadKit/Sources/QuadSessions/LocalSessionStore.swift#L73) · [Workspace+Sessions.swift:11](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Sessions.swift#L11)

### 8.3 Changes and Turn Outline count edits before execution succeeds

**Medium.** A tool call with no result has isError false. A still-pending or interrupted write can appear as an applied file change, including added and deleted line counts. Require a successful result for applied-change summaries. [FileChanges.swift:28](Packages/QuadKit/Sources/QuadUI/TranscriptModes/FileChanges.swift#L28) · [TranscriptRow.swift:64](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptRow.swift#L64) · [TurnOutline.swift:28](Packages/QuadKit/Sources/QuadUI/TranscriptModes/TurnOutline.swift#L28)

### 8.4 Compact view hides result-only failures

**Medium.** Compact mode discards every turn footer. When the CLI returns an error result without separate assistant error text, the default view gives no failure indication. Retain error footers as Messages Only already does. [TranscriptDisplayItem.swift:40](Packages/QuadKit/Sources/QuadUI/TranscriptModes/TranscriptDisplayItem.swift#L40) · [TranscriptFold+Messages.swift:53](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptFold+Messages.swift#L53)

### 8.5 Hosted background work is shown as idle

**Medium.** At the end of the foreground turn, hosted phase overrides the monitor’s background-work phase. A still-running shell or agent can disappear from the Running board and Dock. Preserve the monitored background state while the hosted session is otherwise idle. [HostedSession+Activity.swift:23](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSession+Activity.swift#L23)

### 8.6 Restoring selection misses newly created and forked sessions

**Low.** Selection is persisted before the CLI provides the stored session ID. Its later arrival does not change selection, so quitting from that session can restore the previous one. Observe the selected session’s persistent ID as well. [SelectionMemory.swift:54](Packages/QuadKit/Sources/QuadUI/Workspace/SelectionMemory.swift#L54)

### 8.7 Overlapping subagents can receive each other’s timeline entries

**Medium.** The stream supplies a parent tool ID, but the fold reduces that to a sidechain flag and the timeline selects the last overlapping interval. Preserve the parent ID through the display model and use time inference only when there is one candidate. [Timeline.swift:70](Packages/QuadKit/Sources/QuadUI/TranscriptModes/Timeline.swift#L70) · [TranscriptFold+Messages.swift:7](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptFold+Messages.swift#L7)

### 8.8 Board cards and timeline spans lack keyboard activation

**Low.** The navigation actions use tap gestures on views with no equivalent focusable button action. Keyboard users cannot activate those controls directly. Use plain buttons or supply equivalent focus and accessibility actions while retaining drag support. [SessionBoardCard.swift:42](Packages/QuadKit/Sources/QuadUI/Board/SessionBoardCard.swift#L42) · [TimelineLanes.swift:50](Packages/QuadKit/Sources/QuadUI/TranscriptModes/TimelineLanes.swift#L50)

### 8.9 Question-only OpenAI messages disappear from the transcript

**Medium.** The installed protocol carries structured user-input questions separately from assistant text. An item with an empty text field and populated questions produces zero rows. Render the question and its choices in the read-only transcript. [CodexHistoryItem.swift:25](Packages/QuadKit/Sources/QuadSessions/Codex/CodexHistoryItem.swift#L25)

### 8.10 A replaced live transcript retains entries from the previous file

**Medium.** The tail restarts at zero on truncation or inode change, but tells the model only about appended entries. The model keeps old rows and deduplicates replacement rows by UUID. If the replacement retains a prefix and shortens the history, removed rows can remain visible. Signal a reset and rebuild the model from the replacement. [TranscriptTail.swift:51](Packages/QuadKit/Sources/QuadSessions/TranscriptTail.swift#L51) · [TranscriptModel.swift:65](Packages/QuadKit/Sources/QuadUI/Transcript/TranscriptModel.swift#L65)

## 9. Duplication

### 9.1 Model tests and transcript UI tests carry duplicate wire fixtures

**Low.** Seven transcript and stream fixtures are byte-identical across the two test targets. An update can leave the model and UI tests exercising different protocol messages. Share those resources or check their equality when fixtures change. [Fixtures.swift:6](Packages/QuadKit/Tests/QuadModelsTests/Fixtures.swift#L6) · [Fixtures.swift:6](Packages/QuadKit/Tests/QuadUITests/Fixtures.swift#L6)

## 10. Cross-cutting recommendations

1. Start with the approval queue, recovered-message display rules and guard-file writes. Exercise each through its normal caller with inert inputs or temporary files.
2. Use one two-owner transcript fixture from submission through Stop, repair, branch selection and resume. Assert both the chosen leaf and the rendered rows.
3. Add the shared UI’s iOS 26 build alongside the macOS app build. Keep a deterministic library-scale benchmark alongside the real-history timing check.

## 11. Review boundaries

The review included the app, six Swift package source targets, five test targets, fake CLI, configuration and the local protocol documentation. Dependency implementations, generated build products, and the internals of Claude Desktop and the Codex binary were outside the source audit. The installed app-server schema was used to check the history adapter. SwiftUI interaction findings were traced through their production event paths, with a separate offscreen state-identity check for the approval queue. No paid live CLI or interactive account sign-in test ran. No app or test source was edited.

## 12. Verification

- **Builds.** The macOS Debug and Release app builds passed. A fresh Debug build reported no Swift compiler warnings. The generic iOS Simulator build of `QuadUI` failed at eight distinct source locations (§4.1).
- **Package tests.** `swift test` reported one failure across the five targets, `TailAndWatchTests.listsRealSessionsQuickly`. With 706 transcripts the listing took 10.37 seconds in the suite and 7.08 seconds in an isolated rerun. The threshold is two seconds. Live CLI and opt-in diagnostic tests retained their default skips.
- **§6.2.** A minimal offscreen SwiftUI host retained the first request’s edit after advancing to the second with the same identity placement. The production allow handler copies that state into the outgoing tool input. [HostedSessionScreen.swift:19](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSessionScreen.swift#L19)
- **§6.5.** Checked the installed ThreadItem and AgentMessageDisplay schema. A synthetic display-hide item produced the original assistant text through the production decoder. [CodexHistoryItem.swift:24](Packages/QuadKit/Sources/QuadSessions/Codex/CodexHistoryItem.swift#L24)
- **§5.4.** The install path collapses every read error to empty Data. The backup writer uses those bytes when the target exists. [GuardInstaller.swift:62](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L62)
- **§5.2.** Traced status computation, secondary owner attachment, guard detection and the final check. Only the selected primary participates in the eligibility decision. [SessionStatusMonitor.swift:42](Packages/QuadKit/Sources/QuadSessions/Status/SessionStatusMonitor.swift#L42)
- **§5.3.** The existing stopMarksForeignTurnsAsSeen test includes the foreign prompt and asserts that the next submit succeeds. [GuardEngine.swift:28](Packages/QuadKit/Sources/QuadGuardCore/GuardEngine.swift#L28)
- **§5.1.** A temporary transcript run through QuadGuardCore and QuadModels returned a repaired newer leaf, then selected the root and refusal for display. [TranscriptEntry.swift:68](Packages/QuadKit/Sources/QuadModels/Transcript/TranscriptEntry.swift#L68)
- **§3.3.** The initial stat, tail reads and final append open the path independently. The append path does not compare the descriptor to the scanned snapshot. [StaleBranchRepair.swift:22](Packages/QuadKit/Sources/QuadGuardCore/StaleBranchRepair.swift#L22)
- **§3.1.** The hosted session enables sending before awaiting start. After an early stop finishes the stream, both driver startup guards can still see a nil process. [HostedSession.swift:43](Packages/QuadKit/Sources/QuadUI/HostedSession/HostedSession.swift#L43)
- **§4.1.** Built the package’s QuadUI scheme for generic iOS Simulator. The compiler identified three deployment-availability errors, four unsupported button styles and one unsupported FileManager property. [Package.swift:7](Packages/QuadKit/Package.swift#L7)
- **§7.1.** Repeated the sole failing test in isolation. The reported cold time was 7.076436 seconds. [SessionListing.swift:26](Packages/QuadKit/Sources/QuadSessions/SessionListing.swift#L26)
- **§3.2.** Both calls can pass canContinue before either async repair or history build finishes. The hosted ID is registered only after both operations. [Workspace+Launch.swift:19](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Launch.swift#L19)
- **§3.4.** After the grace period the driver calls terminate and returns. Workspace reload immediately starts reading and repairing the old process’s transcript. [CLIDriver.swift:80](Packages/QuadKit/Sources/QuadDriver/CLIDriver.swift#L80)
- **§3.5.** The write path receives original bytes from an earlier read. Neither backup nor replacement compares them to the current file. [GuardInstaller.swift:62](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller.swift#L62)
- **§5.5.** A synthetic turn with two Read calls sharing a parent and response ID returned only the second call and its result. [Transcript+ActivePath.swift:23](Packages/QuadKit/Sources/QuadModels/Display/Transcript+ActivePath.swift#L23)
- **§5.14.** Workspace discards the Outcome returned by repairIfNeeded even on the path where a known dead end could not be repaired. [Workspace+Guard.swift:39](Packages/QuadKit/Sources/QuadUI/Workspace/Workspace+Guard.swift#L39)
- **§6.1.** Ran the real installer against a temporary settings file and benign helper. The original and replacement were mode 0600, the backup was 0644. [GuardInstaller+Files.swift:26](Packages/QuadKit/Sources/QuadDriver/Guard/GuardInstaller+Files.swift#L26)
- **Other probes.** A temporary organizer store lost saved tags after a pre-load pin (§5.12). An approved numeric tool identifier changed by one (§6.4). An OpenAI question-only item produced no rows (§8.9). Remaining findings are based on source-path analysis unless their descriptions give a specific measurement or fixture.
