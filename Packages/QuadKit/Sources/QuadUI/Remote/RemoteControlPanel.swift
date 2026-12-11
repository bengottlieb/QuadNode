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

/// While its Mac lets the session be controlled (or taken over: `RemoteSendMode`), the approval card (Allow / Deny
/// only; an AskUserQuestion request shows its question card without buttons: it's answered on its own Mac) and the composer; otherwise one line saying why it can only be followed. The typed prompt stays until its Mac
/// has taken it (also while a takeover there briefly shows the session as not running); it shows in the transcript when
/// its lines arrive from there. A command that didn't go through leaves a short line above the composer. On macOS,
/// "Move to this Mac…" sits beside Send (or the follow-only line) when its Mac says whether it can move.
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

	var body: some View {
		VStack(spacing: 0) {
			if let mode = RemoteSendMode(state) {
				if let approval = state.approvals.first {
					Group {
						if let ask = approval.request.askUserQuestion {
							AskUserQuestionCard(id: nil, ask: ask, result: nil)
						} else {
							ApprovalCard(request: approval.request, queuedCount: state.approvals.count - 1, isRemote: true) { decision in
								send(.decision(requestID: approval.requestID, decision: decision))
							}
						}
					}
					.id(approval.requestID)
					.padding(.horizontal)
				}
				if let caption = RemoteControlText.caption(mode, nodeName: remote.nodeName) {
					RemoteControlLine(text: caption, systemImage: "arrow.right.circle")
				}
				if let problem = RemoteControlText.problem(latestID.flatMap { nodeLink.sentCommands[$0]?.status }, nodeName: remote.nodeName) {
					RemoteControlLine(text: problem, systemImage: "exclamationmark.triangle")
				}
				PromptComposer(draft: $draft, isTurnRunning: state.isTurnRunning, suggestion: state.promptSuggestion, canSend: canSend, send: { sendPrompt(mode) }, stop: { send(.interrupt) }) {
					#if os(macOS)
						RemoteMoveButton(workspace: workspace, state: state, remote: remote, title: title)
					#endif
				}
			} else {
				HStack {
					RemoteNoteBar(text: Text(RemoteControlText.followOnly(state, remote: remote)), systemImage: "eye")
					#if os(macOS)
						RemoteMoveButton(workspace: workspace, state: state, remote: remote, title: title)
							.padding(.trailing)
					#endif
				}
				.background(.bar)
			}
		}
		.onChange(of: promptID.flatMap { nodeLink.sentCommands[$0]?.status }) { _, status in
			guard let status, status != .sending else { return }
			if status == .done, draft == submitted { draft = "" }
			promptID = nil
		}
		.onChange(of: draft.isEmpty, initial: true) { _, isEmpty in workspace.noteDraft(isEmpty: isEmpty, for: key) }
		.onDisappear { workspace.noteDraft(isEmpty: true, for: key) }
	}

	private var canSend: Bool {
		promptID == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}

	private func sendPrompt(_ mode: RemoteSendMode) {
		guard canSend else { return }
		submitted = draft
		promptID = send(mode.command(draft.trimmingCharacters(in: .whitespacesAndNewlines)))
	}

	@discardableResult private func send(_ kind: SessionCommand.Kind) -> UUID {
		let id = nodeLink.sendCommand(kind, to: key)
		latestID = id
		return id
	}
}

/// One short line above the remote composer: where a prompt goes, or why the last command didn't go through.
struct RemoteControlLine: View {
	let text: String
	let systemImage: String

	var body: some View {
		Label(text, systemImage: systemImage)
			.font(.callout)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding([.horizontal, .top])
	}
}
