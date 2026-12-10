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
		case .nodesDeleted(let ids):
			for id in ids { dropCloudNode(id) }
			updateFollowRoutes()
		}
	}

	/// Forgets a node whose record is gone from iCloud; a snapshot Nearby delivered stays listed.
	private func dropCloudNode(_ id: String) {
		cloudNodes[id] = nil
		if remoteNodes[id]?.source == .cloud { remoteNodes[id] = nil }
	}

	/// Keeps the record's snapshot unless it's this node's own (under its current or previous id), can't be read, isn't
	/// accepted (`accepts(_:)`: a version below `NodeSnapshot.minimumAcceptedVersion`, or a test instance on another Mac),
	/// or is older than the one held for that node.
	private func receive(_ record: NodeCloudRecord) {
		guard let node, ![node.id, retiredNodeID].contains(record.nodeID), let snapshot = try? NodeSnapshot.decode(record.snapshot), ![node.id, retiredNodeID].contains(snapshot.node.id), accepts(snapshot) else { return }
		let remote = RemoteNode(snapshot: snapshot, receivedAt: min(record.updatedAt, .now), source: .cloud, isConnected: false)
		if let held = cloudNodes[remote.id], Self.isAtLeastAsNew(held, than: remote) { return }
		cloudNodes[remote.id] = remote
		listCloudSnapshot(of: remote.id)
		updateFollowRoutes()
	}

	/// Lists the node's cloud snapshot unless the node is connected over the local network or what's listed is as new.
	/// Either way the listed node's `lastHeardAt` takes the cloud record's date if that's later (a keep-alive republish).
	func listCloudSnapshot(of id: String) {
		guard let cloud = cloudNodes[id] else { return }
		let heard = max(cloud.lastHeardAt, remoteNodes[id]?.lastHeardAt ?? cloud.lastHeardAt)
		if let held = remoteNodes[id], held.isConnected || Self.isAtLeastAsNew(held, than: cloud) {
			if held.lastHeardAt < heard { remoteNodes[id]?.lastHeardAt = heard }
			return
		}
		var listed = cloud
		listed.lastHeardAt = heard
		remoteNodes[id] = listed
	}

	/// Compared by generation date, then by when it arrived (a republished snapshot is newer news of the same state).
	static func isAtLeastAsNew(_ lhs: RemoteNode, than rhs: RemoteNode) -> Bool {
		(lhs.snapshot.generatedAt, lhs.receivedAt) >= (rhs.snapshot.generatedAt, rhs.receivedAt)
	}
}
