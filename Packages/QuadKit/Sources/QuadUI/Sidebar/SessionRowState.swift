import Foundation
import QuadSessions

extension SessionStateStyle {
	/// A sidebar row's leading symbol: its board lane's (`Workspace.sidebarLane(for:)`), except that a stalled or crashed
	/// process shows as that, unless the session is done.
	init(row lane: SessionBoardStatus, status: SessionProcessStatus?) {
		if lane != .done, let status, status.phase == .stale {
			self.init(status)
		} else {
			self.init(lane)
		}
	}
}

extension StatusText {
	/// A sidebar row's second line while the session needs you or runs: why it needs you (`reason`, else what its owner
	/// waits for, else the compact label), or what it's doing (else the compact label). Nil in the other lanes, where the
	/// row shows its project, branch, time and cost instead.
	static func rowCaption(_ status: SessionProcessStatus, lane: SessionBoardStatus, reason: String?, now: Date) -> String? {
		switch lane {
		case .needsYou: reason ?? waiting(status) ?? compact(status, now: now)
		case .running: activity(status, now: now) ?? compact(status, now: now)
		case .unresolved, .paused, .done: nil
		}
	}

	/// The leading symbol's tooltip: the compact label and its longer form, or the lane's name when nothing runs the session.
	static func rowSymbolHelp(_ status: SessionProcessStatus?, lane: SessionBoardStatus, now: Date) -> String {
		guard let status, status.phase != .inactive else { return lane.displayName }
		return [compact(status, now: now) ?? status.phase.displayName, tooltip(status, now: now)].joined(separator: "\n")
	}
}
