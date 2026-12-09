import Foundation
import QuadSessions

extension StatusText {
	/// A board card's phase line in `lane`, without the word the lane already says: nothing for a session working in
	/// Running (its activity line says what it's doing) or idle in Paused, and only the reason ("Permission") for one
	/// waiting in Needs You. Everything else reads as `compact`.
	static func boardPhase(_ status: SessionProcessStatus, in lane: SessionBoardStatus, now: Date) -> String? {
		switch (lane, status.phase) {
		case (.running, .inFlight), (.paused, .idle): nil
		case (.needsYou, .waitingForYou): waitingKind(status)?.capitalizedFirst
		default: compact(status, now: now)
		}
	}
}

extension SessionBoardStatus {
	/// The dashed unresolved mark is left off cards in lanes that already say the session is unresolved or running.
	var showsUnresolvedMark: Bool {
		switch self {
		case .running, .unresolved: false
		case .needsYou, .paused, .done: true
		}
	}
}
