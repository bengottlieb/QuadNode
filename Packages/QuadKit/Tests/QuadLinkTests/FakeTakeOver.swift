import Foundation
import Observation
import QuadModels
@testable import QuadLink

/// Stands in for the app's takeover of `s1` on the owner (`NodeLink.takeOverAvailability` / `takeOverSession`): says
/// whether it's available, records each takeover asked for, and answers with `outcome`; while `isHeld`, a takeover
/// waits for `release()`.
@MainActor @Observable final class FakeTakeOver {
	struct Request: Equatable {
		let sessionID: String
		let prompt: String?
		var answering: String? = nil
	}

	var availability: SessionTakeOver? = .available
	/// The pending question a takeover may answer although `availability` is blocked (`NodeLink.questionTakeOver`).
	var question: String?
	var outcome: SessionCommandResult.Outcome = .done
	var isHeld = false
	private(set) var requests: [Request] = []
	@ObservationIgnored private var waiting: [CheckedContinuation<Void, Never>] = []

	func perform(_ sessionID: String, prompt: String?, answering: String? = nil) async -> SessionCommandResult.Outcome {
		requests.append(Request(sessionID: sessionID, prompt: prompt, answering: answering))
		if isHeld { await withCheckedContinuation { waiting.append($0) } }
		return outcome
	}

	func release() {
		isHeld = false
		waiting.forEach { $0.resume() }
		waiting = []
	}
}

extension LinkedNodes {
	/// The owner offers `fake`'s takeover for `s1` (and nothing else).
	func offerTakeOver(_ fake: FakeTakeOver) {
		owner.takeOverAvailability = { id in id == "s1" ? fake.availability : nil }
		owner.takeOverSession = { id, prompt, answering in await fake.perform(id, prompt: prompt, answering: answering) }
		owner.questionTakeOver = { id in id == "s1" ? fake.question : nil }
	}
}
