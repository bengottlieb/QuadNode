import Foundation
import QuadModels

/// Writing and deleting this node's node-to-node records in iCloud (docs/protocol.md §8). Every write and delete goes
/// through here, one at a time and in order, and is remembered in `cloudLink.own` until deleted; pending writes are
/// sent at most once every `cloudSendInterval` (always the latest), rather than waiting for SyncEngine's batch.
extension NodeLink {
	/// Writes `message` (replacing this node's record of the same name); false when the iCloud side isn't running or
	/// the message is over its zone's budget (nothing is written).
	@discardableResult func cloudSave(_ message: NodeCloudMessage) -> Bool {
		guard let cloud, cloudRun != nil, let node, message.senderNodeID == node.id, message.fitsBudget else { return false }
		cloudLink.own[message.name] = message
		enqueueCloud { await cloud.save([message]) }
		return true
	}

	/// Deletes those of this node's records that it still holds.
	func cloudDelete(_ names: [String]) {
		deleteCloudRecords(names.compactMap { cloudLink.own.removeValue(forKey: $0)?.id })
	}

	/// Deletes records this node no longer tracks (leftovers of its own, or anyone's long past their use).
	func deleteCloudRecords(_ ids: [NodeCloudMessage.ID]) {
		guard let cloud, cloudRun != nil, !ids.isEmpty else { return }
		enqueueCloud { await cloud.delete(ids) }
	}

	private func enqueueCloud(_ operation: @escaping @Sendable () async -> Void) {
		let previous = cloudLink.operations
		cloudLink.operations = Task {
			await previous?.value
			await operation()
		}
		requestCloudSend()
	}

	/// Sends what's pending once `cloudSendInterval` has passed since the last send; one pending send picks up every
	/// write and delete made before it fires.
	func requestCloudSend() {
		guard let cloud, isCloudStarted, cloudLink.pendingSend == nil else { return }
		let wait = cloudLink.lastSend.map { max(.zero, $0.advanced(by: followSettings.cloudSendInterval) - ContinuousClock.now) } ?? .zero
		cloudLink.pendingSend = Task { [weak self] in
			do { try await Task.sleep(for: wait) } catch { return }
			guard let self else { return }
			cloudLink.pendingSend = nil
			cloudLink.lastSend = .now
			await cloudLink.operations?.value
			await cloud.send()
		}
	}

	/// This node's records older than the follow lifetime that nothing rewrites or ends (markers no longer refreshed,
	/// refusals, commands and their results) are deleted; feed records go when their follow ends.
	func sweepOwnCloudRecords(now: Date = .now) {
		let kinds: Set<NodeCloudMessage.Kind> = [.follow, .unavailable, .command, .commandResult]
		let expired = cloudLink.own.values.filter { kinds.contains($0.kind) && now.timeIntervalSince($0.updatedAt) > followSettings.cloudLifetime }
		cloudDelete(expired.map(\.name))
	}

	/// Sharing stops: ends the follows served through iCloud and deletes every record of this node (the deletes go up
	/// with the next sync, even after a relaunch), then forgets the iCloud bookkeeping. Returns the queue to wait for.
	func endCloudLink() -> Task<Void, Never>? {
		stopServing(throughICloud: true)
		cloudDelete(Array(cloudLink.own.keys))
		let operations = cloudLink.operations
		cloudLink.loop?.cancel()
		cloudLink.pendingSend?.cancel()
		cloudLink.transferFetch?.cancel()
		cloudLink = CloudLinkState()
		return operations
	}
}
