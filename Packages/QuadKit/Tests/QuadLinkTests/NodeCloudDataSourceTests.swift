import CloudKit
import Foundation
import QuadModels
import SyncEngine
import Testing
@testable import QuadLink

/// What the data source hands SyncEngine and passes on. Called directly; no engine, no CloudKit.
struct NodeCloudDataSourceTests {
	let source = NodeCloudDataSource()

	private func record(_ node: String, bytes: String = "{}") -> NodeCloudRecord {
		NodeCloudRecord(nodeID: node, updatedAt: LinkSample.start, snapshot: Data(bytes.utf8))
	}

	@Test func offersOnlyThisNodesPendingRecordWhileBegun() async {
		source.setPending(record("here"))
		#expect(await source.pendingModifications(batchSize: nil).isEmpty)
		source.begin(nodeID: "here")
		source.setPending(record("elsewhere"))
		#expect(await source.pendingModifications(batchSize: nil).isEmpty)
		source.setPending(record("here"))
		let pending = await source.pendingModifications(batchSize: nil)
		#expect(pending.map(\.recordID) == [NodeCloudRecord.recordID(nodeID: "here")])
		source.end()
		#expect(await source.pendingModifications(batchSize: nil).isEmpty)
	}

	@Test func savedRecordClearsOnlyTheSameBytes() async {
		source.begin(nodeID: "here")
		source.setPending(record("here", bytes: "{\"a\":1}"))
		await source.markRecordSaved(record("here", bytes: "{}").makeRecord())
		#expect(await source.pendingModifications(batchSize: nil).count == 1)
		await source.markRecordSaved(record("here", bytes: "{\"a\":1}").makeRecord())
		#expect(await source.pendingModifications(batchSize: nil).isEmpty)
	}

	@Test func conflictKeepsTheServerCopyToSaveOver() async {
		source.begin(nodeID: "here")
		source.setPending(record("here", bytes: "{\"mine\":1}"))
		let server = record("here", bytes: "{\"theirs\":1}").makeRecord()
		await source.resolveConflict(clientRecord: record("here").makeRecord(), serverRecord: server)
		let pending = await source.pendingModifications(batchSize: nil)
		#expect(pending.first === server)
		#expect(NodeCloudRecord(record: server)?.snapshot == Data("{\"mine\":1}".utf8))
	}

	@Test func downloadsArePassedOnOnlyWhileBegun() async {
		let events = source.events()
		var iterator = events.makeAsyncIterator()
		_ = await source.didDownloadRecords([record("dropped").makeRecord()])
		source.begin(nodeID: "here")
		_ = await source.didDownloadRecords([record("here").makeRecord(), record("studio").makeRecord()])
		guard case .received(let records) = await iterator.next() else { Issue.record("expected records"); return }
		#expect(records.map(\.nodeID) == ["here", "studio"])
		await source.syncCompleted(withError: CKError(.notAuthenticated))
		guard case .synced(let error) = await iterator.next() else { Issue.record("expected a sync result"); return }
		#expect(error == NodeLinkUnavailable.signIn.reason)
	}

	/// The node's own downloaded record becomes the copy the next save goes over.
	@Test func ownDownloadedRecordIsTheServerCopy() async {
		source.begin(nodeID: "here")
		let own = record("here").makeRecord()
		_ = await source.didDownloadRecords([own])
		source.setPending(record("here", bytes: "[]"))
		#expect(await source.pendingModifications(batchSize: nil).first === own)
		#expect(await source.existingRecord(matching: own.recordID) === own)
	}

	/// Another node's deleted snapshot record is passed on by node id; this node's own isn't.
	@Test func deletedNodeRecordsArePassedOn() async {
		let events = source.events()
		var iterator = events.makeAsyncIterator()
		source.begin(nodeID: "here")
		let deleted = ["here", "old-studio"].map { SyncEngine.DeletedRecord(id: NodeCloudRecord.recordID(nodeID: $0), type: NodeCloudRecord.recordType) }
		await source.didDeleteRecords(deleted)
		guard case .nodesDeleted(let ids) = await iterator.next() else { Issue.record("expected deleted nodes"); return }
		#expect(ids == ["old-studio"])
	}
}
