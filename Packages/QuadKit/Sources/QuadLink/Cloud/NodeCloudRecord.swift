import Foundation
import QuadModels

/// One node's latest snapshot as stored in iCloud: one record per node (named by its node id) in the `NodeSnapshots`
/// zone of the user's private database (`ICloudNodeLinkKey.defaultContainer`). Nothing else is stored: no account or
/// user record name.
public struct NodeCloudRecord: Sendable, Hashable {
	public static let recordType = "NodeSnapshot"
	public static let zoneName = "NodeSnapshots"
	/// The largest snapshot stored, leaving room under CloudKit's 1 MB record limit for the other fields and metadata.
	public static let snapshotByteBudget = 900_000

	/// `NodeInfo.id` of the node that published it; also the record's name.
	public var nodeID: String
	/// When the node published it.
	public var updatedAt: Date
	/// `NodeSnapshot.encoded()` bytes, trimmed to `snapshotByteBudget` (`NodeSnapshot.encodedForCloud()`).
	public var snapshot: Data

	public init(nodeID: String, updatedAt: Date, snapshot: Data) {
		self.nodeID = nodeID
		self.updatedAt = updatedAt
		self.snapshot = snapshot
	}
}
