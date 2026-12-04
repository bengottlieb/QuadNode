import Foundation
import Synchronization
@preconcurrency import SyncEngine

/// What SyncEngine uploads and where downloads go: at most one pending record (this node's latest), and the server's
/// copy of it so a save carries its change tag. Other nodes' records go out as `NodeCloudEvent.received`. Between
/// `end()` and the next `begin(nodeID:)` it offers nothing and drops downloads. SyncEngine calls in from its own actor
/// (Swift 5 mode, no Sendable annotations); every piece of state sits behind one lock.
final class NodeCloudDataSource: SyncEngineDataSource, @unchecked Sendable {
	private struct State {
		var recordID: CKRecord.ID?
		var pending: NodeCloudRecord?
		var serverRecord: CKRecord?
		var continuation: AsyncStream<NodeCloudEvent>.Continuation?
	}

	private let state = Mutex(State())

	func events() -> AsyncStream<NodeCloudEvent> {
		AsyncStream { continuation in
			let previous = state.withLock { state in
				defer { state.continuation = continuation }
				return state.continuation
			}
			previous?.finish()
		}
	}

	func begin(nodeID: String) {
		state.withLock { $0.recordID = NodeCloudRecord.recordID(nodeID: nodeID) }
	}

	func end() {
		state.withLock { $0 = State(continuation: $0.continuation) }
	}

	func setPending(_ record: NodeCloudRecord) {
		state.withLock { state in
			guard state.recordID == NodeCloudRecord.recordID(nodeID: record.nodeID) else { return }
			state.pending = record
		}
	}

	private func yield(_ event: NodeCloudEvent) {
		_ = state.withLock { $0.recordID == nil ? nil : $0.continuation }?.yield(event)
	}

	// MARK: SyncEngineDataSource

	func pendingModifications(batchSize: Int?) async -> [CKRecord] {
		state.withLock { state in
			guard let pending = state.pending, let id = state.recordID else { return [] }
			let record = state.serverRecord ?? CKRecord(recordType: NodeCloudRecord.recordType, recordID: id)
			pending.write(to: record)
			return [record]
		}
	}

	func markRecordSaved(_ record: CKRecord) async {
		state.withLock { state in
			guard record.recordID == state.recordID else { return }
			state.serverRecord = record
			// Compared by bytes: CloudKit keeps dates to the millisecond, so `updatedAt` may not round-trip exactly.
			if let saved = NodeCloudRecord(record: record), saved.snapshot == state.pending?.snapshot { state.pending = nil }
		}
	}

	/// Keeps the server's copy (and its change tag); the pending record stays, and SyncEngine sends it again.
	func resolveConflict(clientRecord: CKRecord, serverRecord: CKRecord) async {
		state.withLock { state in
			if serverRecord.recordID == state.recordID { state.serverRecord = serverRecord }
		}
	}

	func didDownloadRecords(_ records: [CKRecord]) async -> [AssetUpdateInfo] {
		let received = state.withLock { state -> [NodeCloudRecord] in
			guard state.recordID != nil else { return [] }
			if let own = records.last(where: { $0.recordID == state.recordID }) { state.serverRecord = own }
			return records.compactMap(NodeCloudRecord.init(record:))
		}
		if !received.isEmpty { yield(.received(received)) }
		return []
	}

	/// Only this node's own record matters: without the server copy, the next save starts a fresh one.
	func didDeleteRecords(_ records: [SyncEngine.DeletedRecord]) async {
		state.withLock { state in
			if records.contains(where: { $0.id == state.recordID }) { state.serverRecord = nil }
		}
	}

	func existingRecord(matching id: CKRecord.ID) async -> CKRecord? {
		state.withLock { id == $0.recordID ? $0.serverRecord : nil }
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
