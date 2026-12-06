import Foundation
import QuadModels

/// Other nodes' snapshots from iCloud, merged with Nearby's: per node the newest snapshot is listed, except that while a
/// node is connected over the local network its Nearby snapshot stays (it's live). A cloud snapshot is never connected,
/// and its `receivedAt` is when that node published it.
extension NodeLink {
	func handle(_ event: NodeCloudEvent) {
		switch event {
		case .received(let records):
			for record in records { receive(record) }
		case .synced(let error):
			guard isCloudStarted else { return }
			cloudState = error.map { .unavailable(reason: $0) } ?? .on
		case .messages(let messages):
			receive(messages)
		case .messagesDeleted(let ids):
			receiveDeletions(ids)
		}
	}

	/// Keeps the record's snapshot unless it's this node's own, can't be read, or is older than the one held for that node.
	private func receive(_ record: NodeCloudRecord) {
		guard let node, record.nodeID != node.id, let snapshot = try? NodeSnapshot.decode(record.snapshot), snapshot.node.id != node.id else { return }
		let remote = RemoteNode(snapshot: snapshot, receivedAt: min(record.updatedAt, .now), source: .cloud, isConnected: false)
		if let held = cloudNodes[remote.id], Self.isAtLeastAsNew(held, than: remote) { return }
		cloudNodes[remote.id] = remote
		listCloudSnapshot(of: remote.id)
		updateFollowRoutes()
	}

	/// Lists the node's cloud snapshot unless the node is connected over the local network or what's listed is as new.
	func listCloudSnapshot(of id: String) {
		guard let cloud = cloudNodes[id] else { return }
		if let held = remoteNodes[id], held.isConnected || Self.isAtLeastAsNew(held, than: cloud) { return }
		remoteNodes[id] = cloud
	}

	/// Compared by generation date, then by when it arrived (a republished snapshot is newer news of the same state).
	static func isAtLeastAsNew(_ lhs: RemoteNode, than rhs: RemoteNode) -> Bool {
		(lhs.snapshot.generatedAt, lhs.receivedAt) >= (rhs.snapshot.generatedAt, rhs.receivedAt)
	}
}
