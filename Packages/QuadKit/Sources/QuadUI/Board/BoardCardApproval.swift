import SwiftUI
import QuadLink
import QuadModels
import QuadSessions

/// The first pending approval a Needs You card can answer in place, and how to answer it: a session hosted here
/// (`HostedSession.respond(to:with:)`), or one on another Mac whose live state carries it and lets this Mac control it
/// (the remote control panel's rule, `RemoteSendMode`, and route, `NodeLink.sendCommand`).
struct BoardApproval {
	let request: PermissionRequest
	let answer: @MainActor (PermissionDecision) -> Void
}

extension Workspace {
	/// Nil for every other card: a session waiting in another app, an unanswered question (an AskUserQuestion request
	/// too: allowing it as is would answer nothing), a refused prompt, or another
	/// Mac's session this Mac has no live state for (only followed sessions have one) or may not control.
	func boardApproval(for session: SessionSummary) -> BoardApproval? {
		if let hosted = hostedSession(for: session), let approval = hosted.fold.pendingApprovals.first, approval.request.askUserQuestion == nil {
			return BoardApproval(request: approval.request) { hosted.respond(to: approval, with: $0) }
		}
		guard let remote = session.remote, let nodeLink else { return nil }
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		guard let state = nodeLink.liveStates[key], RemoteSendMode(state) != nil, let approval = state.approvals.first, approval.request.askUserQuestion == nil else { return nil }
		return BoardApproval(request: approval.request) { nodeLink.sendCommand(.decision(requestID: approval.requestID, decision: $0), to: key) }
	}
}

/// Deny (no message) and Allow (once, with the request's input unchanged) for a card's first pending approval. Always
/// allow and editing a command stay on the session's full approval card.
struct BoardCardApprovalButtons: View {
	let approval: BoardApproval

	var body: some View {
		let tool = approval.request.displayName ?? approval.request.toolName
		HStack {
			Spacer(minLength: 0)
			Button("Deny", role: .destructive) { approval.answer(.deny(message: "The user denied this tool call.")) }
				.help("Deny \(tool)")
			Button("Allow") { approval.answer(.allow(updatedInput: approval.request.input)) }
				.buttonStyle(.borderedProminent)
				.help("Allow \(tool) once")
		}
		.controlSize(.small)
	}
}
