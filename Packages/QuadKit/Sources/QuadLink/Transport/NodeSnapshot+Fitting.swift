import Foundation
import Nearby
import QuadModels

extension NodeSnapshot {
	/// `encoded()`, trimmed until `fits` accepts it: keeps the newest half of the sessions (the builder orders them newest
	/// first) and the projects they use, halving again as needed. Trimming lives here, with the transport whose frame
	/// limit needs it, rather than in the builder: the builder's `limit` is the normal cap and rarely comes close.
	func encoded(fitting fits: (Data) throws -> Bool) throws -> Data {
		var data = try encoded()
		var trimmed = self
		while try !fits(data), !trimmed.sessions.isEmpty {
			trimmed.sessions = Array(trimmed.sessions.prefix(trimmed.sessions.count / 2))
			let used = Set(trimmed.sessions.map(\.project))
			trimmed.projects = projects.filter { used.contains($0.id) }
			data = try trimmed.encoded()
		}
		return data
	}

	/// The encoded snapshot, trimmed so its `NodeSnapshotMessage` fits in one Nearby frame.
	func encodedForNearby() throws -> Data {
		try encoded { data in try Data(nearbyMessage: NodeSnapshotMessage(snapshot: data)).count <= NodeSnapshotMessage.wireByteBudget }
	}

	/// The encoded snapshot, trimmed to fit in one CloudKit record (`NodeCloudRecord.snapshotByteBudget`).
	func encodedForCloud() throws -> Data {
		try encoded { $0.count <= NodeCloudRecord.snapshotByteBudget }
	}
}
