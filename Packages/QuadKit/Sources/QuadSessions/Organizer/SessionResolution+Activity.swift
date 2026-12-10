import Foundation
import QuadModels

/// What keeps a session running, for an unresolved session's reason.
extension SessionResolution {
	public enum Activity: Sendable, Hashable {
		/// A turn is in flight.
		case turn
		/// Background work (a background task or subagent) runs after the turn.
		case backgroundWork
		/// A process has it open and it waits on you mid-turn (a permission prompt, an approval in QuadNode).
		case waitingMidTurn
	}

	/// In flight or background work, or waiting for you while a process has it open and the wait isn't only an
	/// unanswered turn-ending ask. The Done flag doesn't matter. Nil when nothing runs.
	public static func activity(_ session: SessionSummary, status: SessionProcessStatus) -> Activity? {
		switch status.phase {
		case .inFlight: return .turn
		case .backgroundWork: return .backgroundWork
		case .waitingForYou: break
		default: return nil
		}
		guard status.owner != nil else { return nil }
		guard let ask = session.pendingAsk ?? session.remote?.session.pendingAsk else { return .waitingMidTurn }
		return status.waitingReason != ask ? .waitingMidTurn : nil
	}

	/// Whether `activity(_:status:)` finds something running.
	public static func isRunning(_ session: SessionSummary, status: SessionProcessStatus) -> Bool {
		activity(session, status: status) != nil
	}
}
