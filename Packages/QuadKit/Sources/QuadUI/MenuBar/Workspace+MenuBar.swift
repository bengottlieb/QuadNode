import Foundation
import QuadSessions

extension Workspace {
	/// The menu bar item's contents, from the status board (`board()`), so it counts exactly what the Needs You and
	/// Running lanes hold.
	public func menuBarSummary(now: Date = .now) -> MenuBarSummary {
		MenuBarSummary(board: board(now: now))
	}

	/// Why the session needs you, on one line: the hosted session's approval or blocked prompt, else the agent's
	/// unanswered ask (`attentionReason(for:)`), else what its process waits for (`StatusText`).
	func menuBarReason(for session: SessionSummary, now: Date = .now) -> String {
		let status = status(for: session, now: now)
		return attentionReason(for: session) ?? StatusText.activity(status, now: now) ?? StatusText.compact(status, now: now) ?? "Needs you"
	}
}
