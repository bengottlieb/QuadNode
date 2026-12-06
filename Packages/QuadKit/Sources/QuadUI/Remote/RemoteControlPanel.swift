import SwiftUI
import QuadLink
import QuadModels
import QuadSessions

/// Below a remote session's live transcript: what this Mac may do with it (docs/protocol.md §7). While its Mac lets it
/// be controlled, the first pending approval and the composer (`RemoteControlPanel`); otherwise one line saying why
/// it can only be followed. Nothing until its Mac has sent the session's live state.
struct RemoteControlBar: View {
	let nodeLink: NodeLink
	let remote: RemoteSession

	var body: some View {
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		if let state = nodeLink.liveStates[key] {
			if let reason = state.reason {
				RemoteNoteBar(text: Text(RemoteControlText.followOnly(reason, remote: remote)), systemImage: "eye")
			} else {
				RemoteControlPanel(nodeLink: nodeLink, key: key, state: state, nodeName: remote.nodeName)
			}
		}
	}
}

/// The approval card (Allow / Deny only) and the composer for a session controlled on another Mac. The typed prompt
/// stays until its Mac has taken it; it shows in the transcript when its lines arrive from there. A command that
/// didn't go through leaves a short line above the composer.
struct RemoteControlPanel: View {
	let nodeLink: NodeLink
	let key: TranscriptFollowKey
	let state: SessionLiveState
	let nodeName: String
	@State private var draft = ""
	/// The prompt being sent and its text, and the latest command of any kind.
	@State private var promptID: UUID?
	@State private var submitted = ""
	@State private var latestID: UUID?

	var body: some View {
		VStack(spacing: 0) {
			if let approval = state.approvals.first {
				ApprovalCard(request: approval.request, queuedCount: state.approvals.count - 1, isRemote: true) { decision in
					send(.decision(requestID: approval.requestID, decision: decision))
				}
				.id(approval.requestID)
				.padding(.horizontal)
			}
			if let problem = RemoteControlText.problem(latestID.flatMap { nodeLink.sentCommands[$0]?.status }, nodeName: nodeName) {
				Label(problem, systemImage: "exclamationmark.triangle")
					.font(.callout)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding([.horizontal, .top])
			}
			PromptComposer(draft: $draft, isTurnRunning: state.isTurnRunning, canSend: canSend, send: sendPrompt, stop: { send(.interrupt) }) {
				EmptyView()
			}
		}
		.onChange(of: promptID.flatMap { nodeLink.sentCommands[$0]?.status }) { _, status in
			guard let status, status != .sending else { return }
			if status == .done, draft == submitted { draft = "" }
			promptID = nil
		}
	}

	private var canSend: Bool {
		promptID == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}

	private func sendPrompt() {
		guard canSend else { return }
		submitted = draft
		promptID = send(.prompt(text: draft.trimmingCharacters(in: .whitespacesAndNewlines)))
	}

	@discardableResult private func send(_ kind: SessionCommand.Kind) -> UUID {
		let id = nodeLink.sendCommand(kind, to: key)
		latestID = id
		return id
	}
}
