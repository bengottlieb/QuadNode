import Foundation

/// One step of moving a session's transcript from the node that owns it to another node, which then continues it
/// (docs/protocol.md §9). Both nodes send them; every step is idempotent by `moveID`.
public struct SessionMove: Sendable, Hashable {
	public enum Step: Sendable, Hashable {
		/// Receiver → owner: may it move, and what would it bring? `existingSize` is the size of the receiver's own copy of
		/// the transcript, if it has one, so the offer can carry the hash of the owner's bytes up to it.
		case prepare(existingSize: UInt64?)
		/// Owner → receiver: whether it can move now and what the receiver should know first. Nothing is marked yet.
		case offer(SessionMoveOffer)
		/// Receiver → owner, after the user confirmed: send it. `existing` is the receiver's copy, if it has one; only the
		/// bytes after it are sent, and only if the owner's file starts with exactly those bytes.
		case start(existing: SessionMoveCopy?)
		/// Receiver → owner: every byte before `offset` arrived.
		case ack(offset: UInt64)
		/// Receiver → owner: the whole snapshot arrived; the SHA-256 (lowercase hex) of the receiver's complete file.
		case received(sha256: String)
		/// Owner → receiver: the owner won't continue the session; install it.
		case commit
		/// Receiver → owner: installed; the owner marks the session moved.
		case installed
		/// Either way: the move is off, and why.
		case abort(reason: String)
		/// A step this version doesn't know (its raw name), or one that couldn't be read; ignored.
		case unknown(String)
	}

	public var moveID: UUID
	public var senderNodeID: String
	public var recipientNodeID: String
	/// The session's id on the owner (`NodeSession.id`); the receiver keeps the same id.
	public var sessionID: String
	public var sentAt: Date
	public var step: Step

	public init(moveID: UUID, senderNodeID: String, recipientNodeID: String, sessionID: String, sentAt: Date = .now, step: Step) {
		self.moveID = moveID
		self.senderNodeID = senderNodeID
		self.recipientNodeID = recipientNodeID
		self.sessionID = sessionID
		self.sentAt = sentAt
		self.step = step
	}

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> SessionMove {
		try NodeSnapshot.decoder().decode(SessionMove.self, from: data)
	}
}

/// A transcript copy a node already has: its size and the SHA-256 (lowercase hex) of those bytes.
public struct SessionMoveCopy: Codable, Sendable, Hashable {
	public var size: UInt64
	public var sha256: String

	public init(size: UInt64, sha256: String) {
		self.size = size
		self.sha256 = sha256
	}
}
