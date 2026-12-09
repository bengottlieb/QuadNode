import Foundation

public extension SessionProcessStatus {
	/// How long a board card's session has been in its lane's state: waiting for you (Needs You) or running its
	/// current turn (Running).
	enum LaneTimer: Sendable, Hashable {
		case waiting(since: Date)
		case running(since: Date)
	}

	/// The card's timer for `lane`: in Needs You, `waitingSince`; in Running, the current turn's start while a turn
	/// runs (not for background work between turns). Nil in other lanes or when the start isn't known.
	func laneTimer(in lane: SessionBoardStatus) -> LaneTimer? {
		switch lane {
		case .needsYou: waitingSince.map { .waiting(since: $0) }
		case .running: phase == .inFlight ? turnStartedAt.map { .running(since: $0) } : nil
		case .unresolved, .paused, .done: nil
		}
	}

	/// Since when the session waits for you: `waitingStartedAt` when known, else the owner's switch to `waiting` (a permission prompt or question in its
	/// app), else the last transcript activity, which for an unanswered ask or a pending approval is the entry that
	/// asked. Nil unless the phase is waiting for you.
	var waitingSince: Date? {
		guard phase == .waitingForYou else { return nil }
		if let waitingStartedAt { return waitingStartedAt }
		if let owner, owner.status == "waiting", let since = owner.statusSince { return since }
		return lastActivityAt
	}
}
