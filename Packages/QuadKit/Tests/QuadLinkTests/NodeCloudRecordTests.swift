import CloudKit
import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The node record's CloudKit form. Builds `CKRecord`s locally only; nothing reaches CloudKit.
struct NodeCloudRecordTests {
	let record = NodeCloudRecord(nodeID: "studio", updatedAt: LinkSample.start, snapshot: Data("{}".utf8))

	@Test func roundTripsThroughACKRecord() throws {
		let ckRecord = record.makeRecord()
		#expect(ckRecord.recordType == "NodeSnapshot")
		#expect(ckRecord.recordID.recordName == "studio")
		#expect(ckRecord.recordID.zoneID.zoneName == "NodeSnapshots")
		#expect(ckRecord.recordID.zoneID.ownerName == CKCurrentUserDefaultName)
		#expect(Set(ckRecord.allKeys()) == ["nodeID", "updatedAt", "snapshot"])
		#expect(NodeCloudRecord(record: ckRecord) == record)
	}

	@Test func readingIsTolerant() {
		let ckRecord = CKRecord(recordType: NodeCloudRecord.recordType, recordID: NodeCloudRecord.recordID(nodeID: "laptop"))
		ckRecord["snapshot"] = Data("{}".utf8)
		ckRecord["nodeID"] = ""
		ckRecord["somethingNewer"] = "ignored"
		let read = NodeCloudRecord(record: ckRecord)
		#expect(read?.nodeID == "laptop")
		#expect(read?.updatedAt == .distantPast)
	}

	@Test func otherTypesAndRecordsWithoutASnapshotAreSkipped() {
		let other = CKRecord(recordType: "Something", recordID: NodeCloudRecord.recordID(nodeID: "laptop"))
		other["snapshot"] = Data("{}".utf8)
		#expect(NodeCloudRecord(record: other) == nil)
		let empty = CKRecord(recordType: NodeCloudRecord.recordType, recordID: NodeCloudRecord.recordID(nodeID: "laptop"))
		empty["snapshot"] = "not bytes"
		#expect(NodeCloudRecord(record: empty) == nil)
	}

	@Test func writingIntoTheServerCopyReplacesItsFields() {
		let server = record.makeRecord()
		let newer = NodeCloudRecord(nodeID: "studio", updatedAt: LinkSample.start.addingTimeInterval(60), snapshot: Data("[]".utf8))
		newer.write(to: server)
		#expect(NodeCloudRecord(record: server) == newer)
	}
}
