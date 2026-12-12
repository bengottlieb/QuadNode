import Foundation
import Observation
import QuadModels
@testable import QuadLink

/// Stands in for the app's reload of `s1` on the owner (`NodeLink.continuedElsewhere` / `reloadSession`): says whether
/// another app continued the hosted session, records each reload asked for, and answers with `outcome` (a `done` one
/// catches the session up); while `isHeld`, a reload waits for `release()`.
@MainActor @Observable final class FakeReload {
	var continued: SessionLiveState.ContinuedElsewhere? = .init(prompt: "Run the tests", app: "desktop")
	var outcome: SessionCommandResult.Outcome = .done
	var isHeld = false
	private(set) var requests: [String] = []
	@ObservationIgnored private var waiting: [CheckedContinuation<Void, Never>] = []

	func perform(_ sessionID: String) async -> SessionCommandResult.Outcome {
		requests.append(sessionID)
		if isHeld { await withCheckedContinuation { waiting.append($0) } }
		if outcome == .done { continued = nil }
		return outcome
	}

	func release() {
		isHeld = false
		waiting.forEach { $0.resume() }
		waiting = []
	}
}

extension LinkedNodes {
	/// The owner reports `fake`'s refusal for `s1` (and nothing else) and reloads through it.
	func offerReload(_ fake: FakeReload) {
		owner.continuedElsewhere = { id in id == "s1" ? fake.continued : nil }
		owner.reloadSession = { id in await fake.perform(id) }
	}
}
