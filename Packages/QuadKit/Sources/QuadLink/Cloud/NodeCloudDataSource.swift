import Foundation
import Synchronization
@preconcurrency import SyncEngine

/// What SyncEngine uploads and where downloads go: this node's latest snapshot record (at most one pending) and its
/// pending node-to-node messages, with the server's copy of each record it rewrites so a save carries its change tag.
/// Other nodes' snapshots go out as `NodeCloudEvent.received`, every message as `.messages`. Between `end()` and the
/// next `begin(nodeID:)` it offers nothing and drops downloads. SyncEngine calls in from its own actor (Swift 5 mode,
/// no Sendable annotations); every piece of state sits behind one lock (`NodeCloudDataSource+SyncEngine.swift`).
final class NodeCloudDataSource: SyncEngineDataSource, @unchecked Sendable {
	struct State {
		var nodeID: String?
		var recordID: CKRecord.ID?
		var pending: NodeCloudRecord?
		var serverRecord: CKRecord?
		var continuation: AsyncStream<NodeCloudEvent>.Continuation?
		/// Messages waiting to go up, by record id.
		var pendingMessages: [CKRecord.ID: NodeCloudMessage] = [:]
		/// The server's copy of this node's request records (rewritten in place); transfer records are written once.
		var messageCopies: [CKRecord.ID: CKRecord] = [:]
	}

	/// The most payload offered in one upload batch (at least one record): CloudKit limits a request's size as well as
	/// each record's.
	static let batchByteBudget = 1_000_000

	let state = Mutex(State())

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
		state.withLock { state in
			state.nodeID = nodeID
			state.recordID = NodeCloudRecord.recordID(nodeID: nodeID)
		}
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

	/// Queues this node's messages (others' and oversized ones are dropped), replacing any pending for the same record.
	func setPending(_ messages: [NodeCloudMessage]) {
		state.withLock { state in
			guard let nodeID = state.nodeID else { return }
			for message in messages where message.senderNodeID == nodeID && message.fitsBudget {
				state.pendingMessages[message.recordID] = message
			}
		}
	}

	/// Drops pending saves of these records and their server copies (they're being deleted).
	func forget(_ ids: [NodeCloudMessage.ID]) {
		state.withLock { state in
			for id in ids.map(NodeCloudMessage.recordID) {
				state.pendingMessages[id] = nil
				state.messageCopies[id] = nil
			}
		}
	}

	func yield(_ event: NodeCloudEvent) {
		_ = state.withLock { $0.recordID == nil ? nil : $0.continuation }?.yield(event)
	}

	/// The upload batch: the snapshot record first, then messages oldest first, within `batchSize` and `batchByteBudget`.
	static func batch(_ state: State, batchSize: Int?) -> [CKRecord] {
		var records: [CKRecord] = []
		var bytes = 0
		if let pending = state.pending, let id = state.recordID {
			let record = state.serverRecord ?? CKRecord(recordType: NodeCloudRecord.recordType, recordID: id)
			pending.write(to: record)
			records.append(record)
			bytes = pending.snapshot.count
		}
		for message in state.pendingMessages.values.sorted(by: { ($0.updatedAt, $0.name) < ($1.updatedAt, $1.name) }) {
			if let batchSize, records.count >= batchSize { break }
			if !records.isEmpty, bytes + message.payload.count > batchByteBudget { break }
			bytes += message.payload.count
			let record = state.messageCopies[message.recordID] ?? message.makeRecord()
			message.write(to: record)
			records.append(record)
		}
		return records
	}
}
