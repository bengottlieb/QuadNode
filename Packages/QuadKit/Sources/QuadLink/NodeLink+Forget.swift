import Foundation
import QuadModels

/// Forgetting another Mac (Settings ▸ Other Macs, "Forget This Mac…"): only a listed node that isn't connected, never
/// this one. It's dropped from `remoteNodes` and the node cache, every follow of its sessions ends, and while the iCloud
/// side has started its record is deleted (`NodeCloudTransport.retire(nodeID:)`: that one record, nothing else), so other
/// nodes drop it too (`.nodesDeleted`). It's listed again once it publishes again (or, with iCloud off here, if its
/// record is fetched later).
extension NodeLink {
	/// Whether `forget(nodeID:)` acts on the node: listed, not this node, not connected now.
	public func canForget(nodeID id: String) -> Bool {
		guard id != node?.id, let remote = remoteNodes[id] else { return false }
		return !remote.isConnected
	}

	/// Forgets the node; false, with nothing done, when `canForget(nodeID:)` refuses. Returns once the cache is saved and
	/// the record's delete was sent (a delete that couldn't be sent stays queued in iCloud's sync).
	@discardableResult public func forget(nodeID id: String) async -> Bool {
		guard canForget(nodeID: id) else { return false }
		cloudNodes[id] = nil
		remoteNodes[id] = nil
		for key in Array(followCounts.keys) where key.nodeID == id { endFollowing(key) }
		updateFollowRoutes()
		await saveNodeCacheNow()
		if isCloudStarted, let cloud { try? await cloud.retire(nodeID: id) }
		return true
	}
}
