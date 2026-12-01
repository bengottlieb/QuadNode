import Foundation
import QuadSessions

/// The Dock tile's state: whether any session is working (all four nodes pulse and all edges flow), and a badge with
/// the number of sessions needing you whenever there are any (nothing if none do). Independent of each other.
public struct DockConstellation: Sendable, Hashable {
	/// All idle, no badge: the tile looks exactly like the app icon.
	public static let idle = DockConstellation(isWorking: false, badge: nil)

	public var isWorking: Bool
	public var badge: String?

	public init(isWorking: Bool, badge: String?) {
		self.isWorking = isWorking
		self.badge = badge
	}

	/// From the phases of every session and hosted session; phases other than waiting and working don't count.
	public init(phases: some Sequence<SessionPhase>) {
		var needsYou = 0
		var working = false
		for phase in phases {
			if phase == .waitingForYou { needsYou += 1 } else if phase.isWorking { working = true }
		}
		isWorking = working
		badge = needsYou > 0 ? "\(needsYou)" : nil
	}
}
