import CloudKit
import Foundation
@preconcurrency import SyncEngine

/// Node-to-node messages (docs/protocol.md §8): saves wait in the data source and deletes in SyncEngine's persisted
/// queue until `send()`; each zone is fetched straight from the server on request.
extension SyncEngineNodeCloud {
	public func save(_ messages: [NodeCloudMessage]) async {
		source.setPending(messages)
		// A delete of the same record still queued (stopped, then followed again) would remove the new one. Transfer
		// records are never rewritten.
		for message in messages where !message.kind.isTransfer { await SyncEngine.instance.cancelDeletedItem(id: message.recordID) }
	}

	public func delete(_ ids: [NodeCloudMessage.ID]) async {
		source.forget(ids)
		await SyncEngine.instance.deleteItems(ids: ids.map(NodeCloudMessage.recordID))
	}

	/// A sync: SyncEngine's fetch (never of the transfer zone), then every pending save and delete.
	public func send() async {
		try? await SyncEngine.instance.sync()
	}

	public func fetchRequests() async {
		await fetch(NodeCloudMessage.requestZoneID)
	}

	/// The one place the transfer zone is fetched; `NodeLink` calls it only while it follows a session through iCloud.
	public func fetchTransfers() async {
		await fetch(NodeCloudMessage.transferZoneID)
	}

	private func fetch(_ zone: CKRecordZone.ID) async {
		do {
			try await SyncEngine.instance.fetchZoneChanges(in: [zone])
		} catch {
			await source.syncCompleted(withError: error)
		}
	}
}
