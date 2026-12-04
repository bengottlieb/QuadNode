import CloudKit
import Foundation

/// The record's CloudKit form. Reading is tolerant: only the snapshot bytes are required; a missing node id falls back
/// to the record name and a missing date to the server's modification date. Unknown fields are ignored.
extension NodeCloudRecord {
	enum Field {
		static let nodeID = "nodeID"
		static let updatedAt = "updatedAt"
		static let snapshot = "snapshot"
	}

	static var zoneID: CKRecordZone.ID { CKRecordZone.ID(zoneName: zoneName) }

	static func recordID(nodeID: String) -> CKRecord.ID {
		CKRecord.ID(recordName: nodeID, zoneID: zoneID)
	}

	/// Nil for another record type or a record without snapshot bytes.
	init?(record: CKRecord) {
		guard record.recordType == Self.recordType, let snapshot = record[Field.snapshot] as? Data else { return nil }
		let nodeID = (record[Field.nodeID] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? record.recordID.recordName
		let updatedAt = record[Field.updatedAt] as? Date ?? record.modificationDate ?? .distantPast
		self.init(nodeID: nodeID, updatedAt: updatedAt, snapshot: snapshot)
	}

	/// Writes this record's fields into `record` (a fresh one, or the server's copy so the save carries its change tag).
	func write(to record: CKRecord) {
		record[Field.nodeID] = nodeID
		record[Field.updatedAt] = updatedAt
		record[Field.snapshot] = snapshot
	}

	/// A new record with this record's id and fields.
	func makeRecord() -> CKRecord {
		let record = CKRecord(recordType: Self.recordType, recordID: Self.recordID(nodeID: nodeID))
		write(to: record)
		return record
	}
}
