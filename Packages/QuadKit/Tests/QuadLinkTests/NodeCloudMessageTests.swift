import CloudKit
import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// Node-to-node records in their CloudKit form, and what the data source does with them. No engine, no CloudKit.
struct NodeCloudMessageTests {
	private func message(_ kind: NodeCloudMessage.Kind, from sender: String = "here", payload: Int = 10) -> NodeCloudMessage {
		NodeCloudMessage(kind: kind, name: NodeCloudMessage.uniqueName(kind), senderNodeID: sender, recipientNodeID: "there", sessionID: "s1", updatedAt: LinkSample.start, payload: Data(count: payload))
	}

	@Test func roundTripsInItsZone() throws {
		for kind in NodeCloudMessage.Kind.allCases {
			let original = message(kind)
			let record = original.makeRecord()
			#expect(record.recordID.zoneID.zoneName == (kind.isTransfer ? "TranscriptTransfer" : "NodeRequests"))
			#expect(record.recordType == (kind.isTransfer ? "TranscriptTransfer" : "NodeRequest"))
			#expect(NodeCloudMessage(record: record) == original)
			#expect(NodeCloudMessage.id(of: record.recordID) == original.id)
		}
	}

	@Test func unknownKindsAndMissingIdsAreSkipped() {
		let record = message(.follow).makeRecord()
		record["kind"] = "teleport"
		#expect(NodeCloudMessage(record: record) == nil)
		let anonymous = message(.command).makeRecord()
		anonymous["senderNodeID"] = nil
		#expect(NodeCloudMessage(record: anonymous) == nil)
	}

	@Test func pairNamesAreStableAndDistinct() {
		let name = NodeCloudMessage.name(.follow, from: "a", to: "b", session: "s")
		#expect(name == NodeCloudMessage.name(.follow, from: "a", to: "b", session: "s"))
		#expect(name != NodeCloudMessage.name(.follow, from: "b", to: "a", session: "s"))
		#expect(name.hasPrefix("follow.") && name.count < 255)
	}

	@Test func dataSourceOffersOwnMessagesWithinBudgetsUntilSaved() async {
		let source = NodeCloudDataSource()
		source.begin(nodeID: "here")
		let own = message(.feedHead)
		source.setPending([own, message(.follow, from: "elsewhere"), message(.command, payload: NodeCloudMessage.requestByteBudget + 1)])
		let pending = await source.pendingModifications(batchSize: nil)
		#expect(pending.map(\.recordID) == [own.recordID])
		await source.markRecordSaved(pending[0])
		#expect(await source.pendingModifications(batchSize: nil).isEmpty)
		// The saved request record is the copy the next save goes over.
		source.setPending([own])
		#expect(await source.pendingModifications(batchSize: nil).first === pending[0])
	}

	@Test func dataSourceSplitsLargeUploads() async {
		let source = NodeCloudDataSource()
		source.begin(nodeID: "here")
		source.setPending((0..<3).map { _ in message(.chunk, payload: 400_000) })
		#expect(await source.pendingModifications(batchSize: nil).count == 2)
		#expect(await source.pendingModifications(batchSize: 1).count == 1)
	}
}
