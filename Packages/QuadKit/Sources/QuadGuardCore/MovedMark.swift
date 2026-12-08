import Foundation

/// A session that is moving or has moved to another node (docs/protocol.md §9): while this mark exists, the guard
/// refuses every prompt for the session on this Mac, in any process, started before or after it was written.
public struct MovedMark: Sendable, Hashable, Codable {
	public enum State: String, Sendable, Hashable, Codable {
		/// The transfer is under way (a lease the owner renews; cleared if it expires).
		case pending
		/// The receiver has every byte and this node gave it up; waiting for the receiver to install it.
		case committed
		/// The receiver installed it and continues it.
		case moved
	}

	public var moveID: UUID
	public var targetNodeID: String
	/// The receiving node's name, for the refusal (`SessionGuard.movedReason(to:)`).
	public var targetNodeName: String
	public var state: State
	/// The transcript's size when the owner took its snapshot for the transfer.
	public var snapshotSize: UInt64
	/// When the mark was last written (the lease of a pending mark runs from it).
	public var at: Date

	public init(moveID: UUID, targetNodeID: String, targetNodeName: String, state: State, snapshotSize: UInt64, at: Date = .now) {
		self.moveID = moveID
		self.targetNodeID = targetNodeID
		self.targetNodeName = targetNodeName
		self.state = state
		self.snapshotSize = snapshotSize
		self.at = at
	}
}
