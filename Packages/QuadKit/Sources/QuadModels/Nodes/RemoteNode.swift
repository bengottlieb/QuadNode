import Foundation

/// Another node as this one knows it: the latest snapshot it published, where that came from, and when.
public struct RemoteNode: Sendable, Hashable, Identifiable {
	/// The path a snapshot arrived by. Every source fills the same collection, keeping the newest snapshot per node.
	public enum Source: String, Sendable, Hashable {
		/// Directly from the node over the local network.
		case nearby
	}

	public var snapshot: NodeSnapshot
	/// When this node received `snapshot`.
	public var receivedAt: Date
	public var source: Source
	/// A live connection to the node is open right now. False means `snapshot` may be stale.
	public var isConnected: Bool

	public init(snapshot: NodeSnapshot, receivedAt: Date, source: Source, isConnected: Bool) {
		self.snapshot = snapshot
		self.receivedAt = receivedAt
		self.source = source
		self.isConnected = isConnected
	}

	/// The node's id (`NodeInfo.id`).
	public var id: String { snapshot.node.id }
}
