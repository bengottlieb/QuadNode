import Foundation
import QuadModels
import QuadSessions

/// Lists the other nodes from `nodeCache` as soon as the link starts, and saves them back when they change, so a
/// cold launch shows their sessions before anything connects. A node heard from since launch always wins over its
/// cached copy.
extension NodeLink {
	/// How long `remoteNodes` must stay unchanged before it's saved (connections flap, snapshots arrive in bursts).
	static let nodeCacheSaveDelay: Duration = .seconds(2)

	/// Once per launch, before anything connects: the cached nodes not heard from yet (and still accepted: a test instance
	/// on another Mac is dropped, and gone from the file at the next save).
	func loadNodeCache() async {
		guard let nodeCache, !isNodeCacheLoaded else { return }
		let cached = await BlockingIO.run { nodeCache.load() }
		isNodeCacheLoaded = true
		for remote in cached where remoteNodes[remote.id] == nil && remote.id != retiredNodeID && remote.id != node?.id && accepts(remote.snapshot) {
			remoteNodes[remote.id] = remote
		}
	}

	/// Saves `remoteNodes` after `nodeCacheSaveDelay`; nothing before the cache was loaded, so an empty launch state
	/// never replaces it.
	func scheduleNodeCacheSave() {
		guard let nodeCache, isNodeCacheLoaded, nodeCacheSave == nil else { return }
		nodeCacheSave = Task { [weak self] in
			try? await Task.sleep(for: Self.nodeCacheSaveDelay)
			guard let self else { return }
			nodeCacheSave = nil
			let nodes = Array(remoteNodes.values)
			_ = await BlockingIO.run { try? nodeCache.save(nodes) }
		}
	}
}
