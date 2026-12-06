import Foundation
import QuadModels
import Synchronization
@testable import QuadLink

/// The fake's node-to-node side: saves and deletes wait until `send()`, which applies them to the hub; fetches deliver
/// what changed in a zone since this fake last fetched it.
extension FakeCloud {
	var sendCount: Int { state.withLock { $0.sendCount } }
	var requestFetchCount: Int { state.withLock { $0.requestFetchCount } }
	var transferFetchCount: Int { state.withLock { $0.transferFetchCount } }

	func save(_ messages: [NodeCloudMessage]) async {
		state.withLock { $0.staged += messages }
	}

	func delete(_ ids: [NodeCloudMessage.ID]) async {
		state.withLock { $0.stagedDeletes += ids }
	}

	func send() async {
		let (saves, deletes) = state.withLock { state in
			defer {
				state.staged = []
				state.stagedDeletes = []
				state.sendCount += 1
			}
			return (state.staged, state.stagedDeletes)
		}
		hub?.apply(saves: saves, deletes: deletes)
	}

	func fetchRequests() async {
		state.withLock { $0.requestFetchCount += 1 }
		hub?.deliver(transfer: false, to: self)
	}

	func fetchTransfers() async {
		state.withLock { $0.transferFetchCount += 1 }
		hub?.deliver(transfer: true, to: self)
	}
}

/// An in-memory iCloud for node-to-node messages, shared by several `FakeCloud`s. Each zone is delivered like a fetch
/// with a change token: what changed since that fake last fetched it, in no particular order. With `pushes` on, every
/// applied send delivers the requests zone to every fake at once (CloudKit's push), never the transfer zone.
final class FakeCloudHub: Sendable {
	struct State {
		var records: [String: (message: NodeCloudMessage, version: Int)] = [:]
		var deleted: [String: Bool] = [:]
		var version = 0
		var clouds: [FakeCloud] = []
		var delivered: [ObjectIdentifier: [String: Int]] = [:]
		var saved: [NodeCloudMessage] = []
		var pushes = true
	}

	private let state = Mutex(State())

	var pushes: Bool {
		get { state.withLock { $0.pushes } }
		set { state.withLock { $0.pushes = newValue } }
	}
	/// What the zones hold now.
	var records: [NodeCloudMessage] { state.withLock { $0.records.values.map(\.message) } }
	var saved: [NodeCloudMessage] { state.withLock { $0.saved } }

	func attach(_ cloud: FakeCloud) {
		state.withLock { $0.clouds.append(cloud) }
	}

	func apply(saves: [NodeCloudMessage], deletes: [NodeCloudMessage.ID]) {
		let clouds = state.withLock { state -> [FakeCloud] in
			for message in saves {
				state.version += 1
				state.records[message.name] = (message, state.version)
				state.deleted[message.name] = nil
				state.saved.append(message)
			}
			for id in deletes where state.records.removeValue(forKey: id.name) != nil {
				state.deleted[id.name] = id.isTransfer
			}
			return state.pushes ? state.clouds : []
		}
		for cloud in clouds { deliver(transfer: false, to: cloud) }
	}

	func deliver(transfer: Bool, to cloud: FakeCloud) {
		let (messages, deletions) = state.withLock { state -> ([NodeCloudMessage], [NodeCloudMessage.ID]) in
			var seen = state.delivered[ObjectIdentifier(cloud)] ?? [:]
			let changed = state.records.values.filter { $0.message.kind.isTransfer == transfer && seen[$0.message.name] != $0.version }
			for record in changed { seen[record.message.name] = record.version }
			let gone = state.deleted.filter { $0.value == transfer && seen[$0.key] != nil }.map { NodeCloudMessage.ID(name: $0.key, isTransfer: transfer) }
			for id in gone { seen[id.name] = nil }
			state.delivered[ObjectIdentifier(cloud)] = seen
			return (changed.map(\.message).shuffled(), gone)
		}
		if !messages.isEmpty { cloud.emit(.messages(messages)) }
		if !deletions.isEmpty { cloud.emit(.messagesDeleted(deletions)) }
	}
}
