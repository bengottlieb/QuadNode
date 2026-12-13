import SwiftUI
import QuadLink
import QuadModels
import QuadSessions

/// Below a remote session's live transcript: what this Mac may do with it (docs/protocol.md §7), in
/// `RemoteControlPanel`. Nothing until its Mac has sent the session's live state.
struct RemoteControlBar: View {
	let nodeLink: NodeLink
	let remote: RemoteSession
	let workspace: Workspace
	let title: String

	var body: some View {
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		if let state = nodeLink.liveStates[key] {
			RemoteControlPanel(nodeLink: nodeLink, key: key, state: state, remote: remote, workspace: workspace, title: title)
		}
	}
}

/// While its Mac lets the session be controlled (or taken over: `RemoteSendMode`), the approval card
/// (`RemoteApprovalCard`) and the composer; otherwise one line saying why it can only be followed. The typed prompt
/// stays until its Mac has taken it (also while a takeover there briefly shows the session as not running); it shows in
/// the transcript when its lines arrive from there. When that Mac's session guard refuses it because another app
/// continued the session, `RemoteContinuedElsewhereRow` offers Reload and the message returns to an empty composer. A command that didn't go through leaves a short line above the composer (or the
/// follow-only line). The composer has one button (`ComposerPrimaryAction.remote`): for a session another app has open
/// there, "Take Over" (sending the typed message along if there is one; on the follow-only line, disabled with the
/// reason) until the session is hosted there, else Send; on macOS, holding ⌥ turns it into "Move to this Mac…" when its
/// Mac says whether it can move.
struct RemoteControlPanel: View {
	let nodeLink: NodeLink
	let key: TranscriptFollowKey
	let state: SessionLiveState
	let remote: RemoteSession
	let workspace: Workspace
	let title: String
	@State private var draft = ""
	/// The prompt being sent and its text, and the latest command of any kind.
	@State private var promptID: UUID?
	@State private var submitted = ""
	@State private var latestID: UUID?
	/// The takeover sent (prompt-less, or Take Over's with the typed message), until the session is hosted there.
	@State private var takeOverID: UUID?
	/// The latest reload sent; like a takeover's, its refusal also shows above the follow-only line.
	@State private var reloadID: UUID?
	@State private var isOptionHeld = false

	var body: some View {
		VStack(spacing: 0) {
			if let mode = RemoteSendMode(state) {
				if let approval = state.approvals.first {
					RemoteApprovalCard(approval: approval, queuedCount: state.approvals.count - 1) { decision in
						send(.decision(requestID: approval.requestID, decision: decision))
					}
				}
				if let continued = state.continuedElsewhere {
					RemoteContinuedElsewhereRow(continued: continued, nodeName: remote.nodeName, isReloading: reloadID.flatMap { nodeLink.sentCommands[$0]?.status } == .sending) { reloadID = send(.reload) }
				}
				if let caption = RemoteControlText.caption(mode, nodeName: remote.nodeName) {
					RemoteControlLine(text: caption, systemImage: "arrow.right.circle")
				}
				if let problem {
					RemoteControlLine(text: problem, systemImage: "exclamationmark.triangle")
				}
				let primary = ComposerPrimaryAction.remote(takeOver: takeOverPhase, move: move, isOptionHeld: isOptionHeld, nodeName: remote.nodeName, sendsDraft: canSend) { takeOver(mode) }
				PromptComposer(draft: $draft, isTurnRunning: state.isTurnRunning, suggestion: state.promptSuggestion, primary: primary ?? .send(isEnabled: canSend, help: RemoteControlText.withMoveHint("Send the message (⌘↩).", isMovable: move != nil)) { sendPrompt(mode) }, canSend: canSend, send: { sendPrompt(mode) }, stop: { send(.interrupt) }) {}
			} else {
				let primary = ComposerPrimaryAction.remote(takeOver: takeOverPhase, move: move, isOptionHeld: isOptionHeld, nodeName: remote.nodeName) { takeOverID = send(.takeOver) }
				RemoteFollowOnlyBar(state: state, remote: remote, problem: latestID == takeOverID || latestID == reloadID ? problem : nil, primary: primary)
			}
		}
		.tracksOptionKey($isOptionHeld)
		.onChange(of: promptID.flatMap { nodeLink.sentCommands[$0]?.status }) { _, status in
			guard let status, status != .sending else { return }
			if status == .done, draft == submitted, state.continuedElsewhere?.prompt != submitted { draft = "" }
			promptID = nil
		}
		.onChange(of: state.continuedElsewhere?.prompt, initial: true) { _, prompt in
			if let prompt, draft.isEmpty { draft = prompt }
		}
		.onChange(of: state.reason == nil) { _, isHosted in if isHosted { takeOverID = nil } }
		.onChange(of: draft.isEmpty, initial: true) { _, isEmpty in workspace.noteDraft(isEmpty: isEmpty, for: key) }
		.onDisappear { workspace.noteDraft(isEmpty: true, for: key) }
	}

	private var problem: String? {
		RemoteControlText.problem(latestID.flatMap { nodeLink.sentCommands[$0]?.status }, nodeName: remote.nodeName, takingOver: latestID != nil && latestID == takeOverID)
	}

	private var takeOverPhase: RemoteTakeOverPhase? {
		RemoteTakeOverPhase(state, sent: takeOverID.flatMap { nodeLink.sentCommands[$0]?.status }, nodeName: remote.nodeName)
	}

	/// "Move to this Mac…" (macOS), which ⌥ puts in the button's place.
	private var move: ComposerPrimaryAction? {
		#if os(macOS)
			ComposerPrimaryAction.move(workspace: workspace, state: state, remote: remote, title: title)
		#else
			nil
		#endif
	}

	private var canSend: Bool {
		promptID == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}

	private func sendPrompt(_ mode: RemoteSendMode) {
		guard canSend else { return }
		submitted = draft
		promptID = send(mode.command(draft.trimmingCharacters(in: .whitespacesAndNewlines)))
	}

	/// Take Over sends the typed message along, as Send does; with none typed, the prompt-less takeover.
	private func takeOver(_ mode: RemoteSendMode) {
		guard canSend else {
			takeOverID = send(.takeOver)
			return
		}
		sendPrompt(mode)
		takeOverID = promptID
	}

	@discardableResult private func send(_ kind: SessionCommand.Kind) -> UUID {
		let id = nodeLink.sendCommand(kind, to: key)
		latestID = id
		return id
	}
}
