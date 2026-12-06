import CloudKit
import Foundation

/// The message's CloudKit form: record type `NodeRequest` in zone `NodeRequests`, or `TranscriptTransfer` in zone
/// `TranscriptTransfer`, with the same fields. Reading is tolerant: a record of another type, of a kind this version
/// doesn't know, or without both node ids is skipped; a missing date reads as the server's modification date, a
/// missing session or payload as empty. Unknown fields are ignored.
extension NodeCloudMessage {
	public static let requestRecordType = "NodeRequest"
	public static let requestZoneName = "NodeRequests"
	public static let transferRecordType = "TranscriptTransfer"
	public static let transferZoneName = "TranscriptTransfer"

	enum Field {
		static let kind = "kind"
		static let senderNodeID = "senderNodeID"
		static let recipientNodeID = "recipientNodeID"
		static let sessionID = "sessionID"
		static let updatedAt = "updatedAt"
		static let payload = "payload"
	}

	static var requestZoneID: CKRecordZone.ID { CKRecordZone.ID(zoneName: requestZoneName) }
	static var transferZoneID: CKRecordZone.ID { CKRecordZone.ID(zoneName: transferZoneName) }

	static func recordID(_ id: ID) -> CKRecord.ID {
		CKRecord.ID(recordName: id.name, zoneID: id.isTransfer ? transferZoneID : requestZoneID)
	}

	/// The message id of a record in one of the two zones; nil for any other zone.
	static func id(of recordID: CKRecord.ID) -> ID? {
		switch recordID.zoneID.zoneName {
		case requestZoneName: ID(name: recordID.recordName, isTransfer: false)
		case transferZoneName: ID(name: recordID.recordName, isTransfer: true)
		default: nil
		}
	}

	var recordID: CKRecord.ID { Self.recordID(id) }
	var recordType: String { kind.isTransfer ? Self.transferRecordType : Self.requestRecordType }

	init?(record: CKRecord) {
		guard record.recordType == Self.requestRecordType || record.recordType == Self.transferRecordType else { return nil }
		guard let kind = (record[Field.kind] as? String).flatMap(Kind.init(rawValue:)), kind.isTransfer == (record.recordType == Self.transferRecordType) else { return nil }
		guard let sender = record[Field.senderNodeID] as? String, let recipient = record[Field.recipientNodeID] as? String, !sender.isEmpty, !recipient.isEmpty else { return nil }
		let updatedAt = record[Field.updatedAt] as? Date ?? record.modificationDate ?? .distantPast
		self.init(kind: kind, name: record.recordID.recordName, senderNodeID: sender, recipientNodeID: recipient, sessionID: record[Field.sessionID] as? String ?? "", updatedAt: updatedAt, payload: record[Field.payload] as? Data ?? Data())
	}

	/// Writes this message's fields into `record` (a fresh one, or the server's copy so the save carries its change tag).
	func write(to record: CKRecord) {
		record[Field.kind] = kind.rawValue
		record[Field.senderNodeID] = senderNodeID
		record[Field.recipientNodeID] = recipientNodeID
		record[Field.sessionID] = sessionID
		record[Field.updatedAt] = updatedAt
		record[Field.payload] = payload
	}

	func makeRecord() -> CKRecord {
		let record = CKRecord(recordType: recordType, recordID: recordID)
		write(to: record)
		return record
	}
}
