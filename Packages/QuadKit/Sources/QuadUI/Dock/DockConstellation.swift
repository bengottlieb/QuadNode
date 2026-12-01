import Foundation
import QuadSessions

/// What one node of the constellation icon shows.
public enum ConstellationNode: Sendable, Hashable {
	case idle
	/// A turn or background work runs: light blue, pulsing, with flowing dashes on its edges.
	case working
	/// Waits on the user: orange.
	case needsYou
}

/// The Dock tile's state: four nodes for the most relevant sessions (needing you first, then working, then idle),
/// and a badge. With more than four relevant sessions the badge shows how many need you (nothing if none do);
/// with four or fewer the nodes already say it all, so there is no badge.
public struct DockConstellation: Sendable, Hashable {
	public static let nodeCount = 4
	/// All idle, no badge: the tile looks exactly like the app icon.
	public static let idle = DockConstellation(nodes: Array(repeating: .idle, count: nodeCount), badge: nil)

	public var nodes: [ConstellationNode]
	public var badge: String?

	public init(nodes: [ConstellationNode], badge: String?) {
		self.nodes = nodes
		self.badge = badge
	}

	/// From the phases of every session and chat; phases other than waiting and working don't count.
	public init(phases: some Sequence<SessionPhase>) {
		var needsYou = 0, working = 0
		for phase in phases {
			if phase == .waitingForYou { needsYou += 1 } else if phase.isWorking { working += 1 }
		}
		let relevant = Array(repeating: ConstellationNode.needsYou, count: needsYou) + Array(repeating: .working, count: working)
		nodes = Array((relevant + Self.idle.nodes).prefix(Self.nodeCount))
		badge = relevant.count > Self.nodeCount && needsYou > 0 ? "\(needsYou)" : nil
	}

	/// Something animates (pulsing nodes, flowing dashes).
	public var hasWorking: Bool { nodes.contains(.working) }
}
