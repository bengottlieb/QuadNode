import CryptoKit
import Foundation

/// One node-to-node record in iCloud (docs/protocol.md §8): following and control between nodes that can't reach each
/// other over the local network. Small ones (`isTransfer` false) live in the `NodeRequests` zone, which every node syncs;
/// transcript chunks and live states live in the `TranscriptTransfer` zone, fetched only by a node with an open follow
/// through iCloud. Every record names its sender and recipient; only the sender writes or deletes it, except that
/// anyone may delete one far past its use (`NodeLink+CloudSweep.swift`). `payload` is the value's `encoded()` bytes.
public struct NodeCloudMessage: Sendable, Hashable {
	public enum Kind: String, Sendable, CaseIterable {
		/// Follower → owner: `TranscriptFollow` (cursor, `sentAt`); deleted to stop.
		case follow
		/// Owner → follower: `TranscriptFeedHead`, rewritten whenever the transfer zone has something new for it.
		case feedHead
		/// Owner → follower: `TranscriptUnavailable`.
		case unavailable
		/// Follower → owner: `SessionCommand`.
		case command
		/// Owner → follower: `SessionCommandResult`.
		case commandResult
		/// Owner → follower, transfer zone: `TranscriptChunk`.
		case chunk
		/// Owner → follower, transfer zone: `SessionLiveState`.
		case liveState
		/// Either way between a session's owner and a node moving it: `SessionMove`, one record per sender and move,
		/// rewritten with each step.
		case move
		/// Owner → receiver, transfer zone: `SessionMoveChunk`, deleted once acked.
		case moveChunk

		public var isTransfer: Bool { self == .chunk || self == .liveState || self == .moveChunk }
	}

	/// A record by name, and which zone it's in.
	public struct ID: Sendable, Hashable {
		public var name: String
		public var isTransfer: Bool

		public init(name: String, isTransfer: Bool) {
			self.name = name
			self.isTransfer = isTransfer
		}
	}

	/// The most payload a request record may carry: small enough that routine syncs stay cheap, big enough for a long
	/// prompt (16 KiB).
	public static let requestByteBudget = 16 << 10
	/// The most payload a transfer record may carry, under CloudKit's 1 MB record limit (as `NodeCloudRecord`'s).
	public static let transferByteBudget = NodeCloudRecord.snapshotByteBudget

	public var kind: Kind
	/// The record's name, unique across both zones (it starts with the kind).
	public var name: String
	public var senderNodeID: String
	public var recipientNodeID: String
	/// The owner's session id (`NodeSession.id`).
	public var sessionID: String
	/// When the sender wrote it.
	public var updatedAt: Date
	public var payload: Data

	public init(kind: Kind, name: String, senderNodeID: String, recipientNodeID: String, sessionID: String, updatedAt: Date = .now, payload: Data) {
		self.kind = kind
		self.name = name
		self.senderNodeID = senderNodeID
		self.recipientNodeID = recipientNodeID
		self.sessionID = sessionID
		self.updatedAt = updatedAt
		self.payload = payload
	}

	public var id: ID { ID(name: name, isTransfer: kind.isTransfer) }

	/// Whether the payload is within its zone's budget; a record over it is never written.
	public var fitsBudget: Bool {
		payload.count <= (kind.isTransfer ? Self.transferByteBudget : Self.requestByteBudget)
	}

	/// The name of the one record of `kind` between two nodes about a session (a follow marker, a feed head, a refusal).
	public static func name(_ kind: Kind, from sender: String, to recipient: String, session: String) -> String {
		let digest = SHA256.hash(data: Data("\(sender)\n\(recipient)\n\(session)".utf8))
		return kind.rawValue + "." + digest.prefix(16).map { String(format: "%02x", $0) }.joined()
	}

	/// The name of a record about one command (the command, or its result).
	public static func name(_ kind: Kind, command id: UUID) -> String {
		kind.rawValue + "." + id.uuidString
	}

	/// The name of a sender's one `move` record for a move.
	public static func name(_ kind: Kind, from sender: String, to recipient: String, move id: UUID) -> String {
		name(kind, from: sender, to: recipient, session: id.uuidString)
	}

	/// The name of a move's chunk record: `moveChunk.<moveID>.<offset>`.
	public static func name(moveChunk id: UUID, offset: UInt64) -> String {
		Kind.moveChunk.rawValue + "." + id.uuidString + "." + String(offset)
	}

	/// A fresh name for a write-once record (a chunk, a live state).
	public static func uniqueName(_ kind: Kind) -> String {
		kind.rawValue + "." + UUID().uuidString
	}
}
