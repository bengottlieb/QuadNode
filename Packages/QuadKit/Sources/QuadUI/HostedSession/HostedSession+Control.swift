import Foundation
import QuadLink
import QuadModels

/// What other nodes may do with a hosted session (docs/protocol.md §7), through the same paths as the local composer
/// and approval card, so this Mac's view follows along: the prompt appears, the approval card goes away.
extension HostedSession: ControllableSession {
	public var isTurnRunning: Bool { fold.isTurnRunning }

	public var promptSuggestion: String? { fold.promptSuggestion }

	public var controlApprovals: [SessionLiveState.Approval] {
		fold.pendingApprovals.map { SessionLiveState.Approval(requestID: $0.id, request: $0.request) }
	}

	public func sendPrompt(_ text: String) -> Bool {
		send(text: text)
	}

	public func answerApproval(_ requestID: String, with decision: PermissionDecision) -> Bool {
		guard let approval = fold.pendingApprovals.first, approval.id == requestID else { return false }
		respond(to: approval, with: decision)
		return true
	}

	public func interruptTurn() {
		interrupt()
	}
}
