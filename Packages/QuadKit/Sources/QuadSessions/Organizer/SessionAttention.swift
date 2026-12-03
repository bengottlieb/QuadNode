import Foundation

/// The badge for a group of sessions (a sidebar project, the whole list): how many need you if any do,
/// else how many are running, else nothing.
public enum SessionAttention: Sendable, Hashable {
	case needsYou(Int)
	case running(Int)
	case none

	public init(needsYou: Int, running: Int) {
		if needsYou > 0 {
			self = .needsYou(needsYou)
		} else if running > 0 {
			self = .running(running)
		} else {
			self = .none
		}
	}

	/// From the sessions' board columns (Needs You and Running count; Paused and Done don't).
	public init(_ statuses: some Sequence<SessionBoardStatus>) {
		var needsYou = 0, running = 0
		for status in statuses {
			if status == .needsYou { needsYou += 1 } else if status == .running { running += 1 }
		}
		self.init(needsYou: needsYou, running: running)
	}

	/// "3 sessions need you", "1 session running"; nil for `.none`.
	public var summary: String? {
		switch self {
		case .needsYou(let count): count == 1 ? "1 session needs you" : "\(count) sessions need you"
		case .running(let count): count == 1 ? "1 session running" : "\(count) sessions running"
		case .none: nil
		}
	}
}
