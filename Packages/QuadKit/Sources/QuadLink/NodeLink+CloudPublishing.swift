import Foundation
import QuadModels

/// Publishing this node's snapshot to iCloud: only when its bytes change, at most once per `cloudInterval` (always the
/// latest), and once `cloudSettleDelay` after the iCloud side has started.
extension NodeLink {
	/// Publishes the latest snapshot once the interval since the last publish has passed; one pending publish at a time
	/// picks up whatever is latest when it fires.
	func scheduleCloudPublish() {
		let wait = lastCloudPublish.map { max(.zero, $0.advanced(by: cloudInterval) - ContinuousClock.now) } ?? .zero
		scheduleCloudPublish(after: wait)
	}

	/// Snapshots handed over while it waits are picked up when it fires.
	func scheduleCloudPublish(after wait: Duration) {
		guard isCloudStarted, pendingCloudPublish == nil else { return }
		pendingCloudPublish = Task { [weak self] in
			do { try await Task.sleep(for: wait) } catch { return }
			await self?.publishToCloud()
		}
	}

	/// With `force`, publishes even unchanged bytes (the keep-alive: the record's `updatedAt` moves).
	func publishToCloud(force: Bool = false) async {
		pendingCloudPublish = nil
		guard isCloudStarted, let cloud, let snapshot = localSnapshot, let data = try? snapshot.encodedForCloud(), force || data != lastCloudPayload else { return }
		lastCloudPayload = data
		lastCloudPublish = .now
		await cloud.publish(NodeCloudRecord(nodeID: snapshot.node.id, updatedAt: .now, snapshot: data))
	}
}
