import Foundation
@preconcurrency import SyncEngine

/// SyncEngine's side of the data source: offering the pending records, confirming saves, keeping server copies, and
/// passing downloads and deletions on.
extension NodeCloudDataSource {
	func pendingModifications(batchSize: Int?) async -> [CKRecord] {
		state.withLock { Self.batch($0, batchSize: batchSize) }
	}

	func markRecordSaved(_ record: CKRecord) async {
		state.withLock { state in
			if record.recordID == state.recordID {
				state.serverRecord = record
				// Compared by bytes: CloudKit keeps dates to the millisecond, so `updatedAt` may not round-trip exactly.
				if let saved = NodeCloudRecord(record: record), saved.snapshot == state.pending?.snapshot { state.pending = nil }
				return
			}
			// A record deleted while its save was on the way keeps no copy: a later record of that name starts afresh.
			guard let saved = NodeCloudMessage(record: record), saved.senderNodeID == state.nodeID else { return }
			let isWanted = state.pendingMessages[record.recordID] != nil || state.messageCopies[record.recordID] != nil
			if !saved.kind.isTransfer, isWanted { state.messageCopies[record.recordID] = record }
			if state.pendingMessages[record.recordID]?.payload == saved.payload { state.pendingMessages[record.recordID] = nil }
		}
	}

	/// Keeps the server's copy (and its change tag); the pending record stays, and SyncEngine sends it again.
	func resolveConflict(clientRecord: CKRecord, serverRecord: CKRecord) async {
		state.withLock { state in
			if serverRecord.recordID == state.recordID { state.serverRecord = serverRecord }
			if state.pendingMessages[serverRecord.recordID] != nil { state.messageCopies[serverRecord.recordID] = serverRecord }
		}
	}

	func didDownloadRecords(_ records: [CKRecord]) async -> [AssetUpdateInfo] {
		let (received, messages) = state.withLock { state -> ([NodeCloudRecord], [NodeCloudMessage]) in
			guard state.recordID != nil else { return ([], []) }
			if let own = records.last(where: { $0.recordID == state.recordID }) { state.serverRecord = own }
			return (records.compactMap(NodeCloudRecord.init(record:)), records.compactMap(NodeCloudMessage.init(record:)))
		}
		if !received.isEmpty { yield(.received(received)) }
		if !messages.isEmpty { yield(.messages(messages)) }
		return []
	}

	/// This node's own snapshot record and messages lose their server copies (the next save starts a fresh record);
	/// deleted messages and other nodes' deleted snapshot records are passed on.
	func didDeleteRecords(_ records: [SyncEngine.DeletedRecord]) async {
		let (deleted, nodes) = state.withLock { state -> ([NodeCloudMessage.ID], [String]) in
			if records.contains(where: { $0.id == state.recordID }) { state.serverRecord = nil }
			for record in records { state.messageCopies[record.id] = nil }
			guard state.recordID != nil else { return ([], []) }
			let nodes = records.filter { $0.id.zoneID == NodeCloudRecord.zoneID && $0.id != state.recordID }.map(\.id.recordName)
			return (records.compactMap { NodeCloudMessage.id(of: $0.id) }, nodes)
		}
		if !deleted.isEmpty { yield(.messagesDeleted(deleted)) }
		if !nodes.isEmpty { yield(.nodesDeleted(nodes)) }
	}

	func existingRecord(matching id: CKRecord.ID) async -> CKRecord? {
		state.withLock { id == $0.recordID ? $0.serverRecord : $0.messageCopies[id] }
	}

	func record(matching id: CKRecord.ID) async -> CKRecord? {
		await existingRecord(matching: id)
	}

	func syncCompleted(withError error: Error?) async {
		yield(.synced(error: error.map { NodeLinkUnavailable(cloudKitError: $0).reason }))
	}

	func pendingAssets() async -> [AssetUpdateInfo] { [] }
	func didDownloadAsset(_ record: CKRecord, forParentID: String) async {}
	func didUploadAsset(_ record: CKRecord, forParentID: String) async {}
	func didFinishLoadingRecords() async {}
	func zoneSyncStarted(_ zoneID: CKRecordZone.ID) {}
	func zoneSyncCompleted(_ zoneID: CKRecordZone.ID) {}
}
