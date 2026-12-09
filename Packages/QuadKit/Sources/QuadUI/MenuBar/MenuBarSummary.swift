import Foundation
import QuadSessions

/// What the menu bar item shows: the board's Needs You lane (this Mac's sessions and other Macs') and how many of the
/// board's Running lane each Mac has, this Mac first, then the others by name.
public struct MenuBarSummary: Sendable {
	/// One Mac's share of the Running lane.
	public struct RunningMac: Sendable, Hashable, Identifiable {
		/// The node id, or nil for this Mac.
		public let nodeID: String?
		public let name: String
		public let count: Int

		public var id: String { nodeID ?? "" }
	}

	public static let thisMacName = "This Mac"

	public let needsYou: [SessionSummary]
	public let running: [RunningMac]

	public init(board: SessionBoard) {
		needsYou = board.sessions(.needsYou)
		var counts: [String?: (name: String, count: Int)] = [:]
		for session in board.sessions(.running) {
			counts[session.remote?.node.id, default: (session.remote?.nodeName ?? Self.thisMacName, 0)].count += 1
		}
		running = counts.map { RunningMac(nodeID: $0.key, name: $0.value.name, count: $0.value.count) }
			.sorted { ($0.nodeID == nil ? 0 : 1, $0.name) < ($1.nodeID == nil ? 0 : 1, $1.name) }
	}

	/// The menu bar item's count: the sessions needing you.
	public var count: Int { needsYou.count }

	/// Nothing needs you and nothing runs on any Mac.
	public var isEmpty: Bool { needsYou.isEmpty && running.isEmpty }
}
