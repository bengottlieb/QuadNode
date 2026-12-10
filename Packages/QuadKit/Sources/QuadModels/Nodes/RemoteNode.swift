import Foundation

/// Another node as this one knows it: the latest snapshot it published, where that came from, and when.
public struct RemoteNode: Sendable, Hashable, Identifiable {
	/// The path a snapshot arrived by. Every source fills the same collection, keeping the newest snapshot per node.
	public enum Source: String, Sendable, Hashable {
		/// Directly from the node over the local network.
		case nearby
		/// From the node's record in the user's private iCloud database, published every few minutes at most.
		case cloud
	}

	public var snapshot: NodeSnapshot
	/// When this node received `snapshot` (over iCloud: when the node published it).
	public var receivedAt: Date
	public var source: Source
	/// A live connection to the node is open right now. False means `snapshot` may be stale.
	public var isConnected: Bool
	/// The latest sign by either path that the node is up: a Nearby snapshot arriving, or its newest iCloud record's
	/// `updatedAt` (a keep-alive republish counts even while the listed snapshot is an older Nearby one). Never before
	/// `receivedAt`.
	public var lastHeardAt: Date

	public init(snapshot: NodeSnapshot, receivedAt: Date, source: Source, isConnected: Bool, lastHeardAt: Date? = nil) {
		self.snapshot = snapshot
		self.receivedAt = receivedAt
		self.source = source
		self.isConnected = isConnected
		self.lastHeardAt = max(receivedAt, lastHeardAt ?? receivedAt)
	}

	/// A node that isn't connected and hasn't been heard from for this long (a day) is no longer listed anywhere.
	public static let retention: TimeInterval = 86_400

	/// Listed: a Mac (not a remote client: `NodeInfo.isRemoteClient`), connected or heard from within `retention`.
	public func isListed(now: Date = .now) -> Bool {
		!snapshot.node.isRemoteClient && (isConnected || receivedAt >= now - Self.retention)
	}

	/// The node's id (`NodeInfo.id`).
	public var id: String { snapshot.node.id }
}
