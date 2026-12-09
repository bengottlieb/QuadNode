import Foundation
import Nearby
import Observation
import QuadModels
@testable import QuadLink

/// Stands in for a hosted session on the owner: records the prompts, answers and interrupts it gets; an answer
/// resolves the first approval, as a hosted session's does.
@MainActor @Observable final class FakeControlledSession: ControllableSession {
	struct Answer: Equatable {
		let requestID: String
		let decision: PermissionDecision
	}

	var isProcessRunning = true
	var isTurnRunning = false
	var isSending = false
	var controlApprovals: [SessionLiveState.Approval] = []
	var promptSuggestion: String?
	private(set) var prompts: [String] = []
	private(set) var answers: [Answer] = []
	private(set) var interrupts = 0

	func sendPrompt(_ text: String) -> Bool {
		guard !isSending else { return false }
		prompts.append(text)
		return true
	}

	func answerApproval(_ requestID: String, with decision: PermissionDecision) -> Bool {
		guard controlApprovals.first?.requestID == requestID else { return false }
		controlApprovals.removeFirst()
		answers.append(Answer(requestID: requestID, decision: decision))
		return true
	}

	func interruptTurn() {
		interrupts += 1
		isTurnRunning = false
	}

	static func approval(_ id: String, command: String = "ls") -> SessionLiveState.Approval {
		let json = #"{"subtype":"can_use_tool","tool_name":"Bash","tool_use_id":"\#(id)","input":{"command":"\#(command)"}}"#
		return SessionLiveState.Approval(requestID: id, request: try! JSONDecoder().decode(PermissionRequest.self, from: Data(json.utf8)))
	}
}
