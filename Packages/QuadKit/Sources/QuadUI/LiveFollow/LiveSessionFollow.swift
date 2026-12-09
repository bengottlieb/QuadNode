import Foundation
import QuadSessions

/// "Follow Live Sessions": while it's on, the detail shows a live session whenever there is one. Live means a turn or
/// background work runs, or it waits for you. A live session shown stays shown; once the one shown isn't live (it
/// ended, or nothing live was shown), the best live session takes its place: one waiting for you first, then the one
/// whose turn started last. With nothing live the selection stays.
enum LiveSessionFollow {
	/// One listed session as the rule sees it.
	struct Candidate: Equatable {
		var id: String
		var phase: SessionPhase
		var turnStartedAt: Date?
	}

	static func isLive(_ phase: SessionPhase) -> Bool {
		phase == .inFlight || phase == .backgroundWork || phase == .waitingForYou
	}

	/// The id to show instead of `current` (nil: keep it). `current` nil means nothing is selected.
	static func target(current: Candidate?, among sessions: [Candidate]) -> String? {
		if let current, isLive(current.phase) { return nil }
		return sessions.filter { isLive($0.phase) && $0.id != current?.id }.min(by: ranksBefore)?.id
	}

	/// Waiting for you first, then the latest turn start (unknown last), then by id so the choice is stable.
	private static func ranksBefore(_ lhs: Candidate, _ rhs: Candidate) -> Bool {
		let lhsWaits = lhs.phase == .waitingForYou, rhsWaits = rhs.phase == .waitingForYou
		if lhsWaits != rhsWaits { return lhsWaits }
		let lhsStart = lhs.turnStartedAt ?? .distantPast, rhsStart = rhs.turnStartedAt ?? .distantPast
		if lhsStart != rhsStart { return lhsStart > rhsStart }
		return lhs.id < rhs.id
	}
}
