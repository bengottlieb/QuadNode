import Foundation
import Nearby
import QuadModels

/// A node's snapshot on the wire: the bytes of `NodeSnapshot.encoded()`. Other message kinds register beside it under
/// their own `quadnode.` kind.
public struct NodeSnapshotMessage: NearbyMessage {
	public static let kind = "quadnode.snapshot"
	/// Raised only for a change older receivers can't read; they ignore messages with another version.
	public static let currentVersion = 1
	/// The largest message sent, as Nearby frames it (`Data(nearbyMessage:)`): a little under Nearby's 1 MiB frame. The
	/// message's JSON base64-encodes the snapshot and Nearby's envelope base64-encodes the message again, escaping every
	/// `/` each time, so the snapshot gets roughly half of this.
	public static let wireByteBudget = 1_000_000

	public var version: Int
	public var snapshot: Data

	public init(snapshot: Data, version: Int = NodeSnapshotMessage.currentVersion) {
		self.version = version
		self.snapshot = snapshot
	}
}
