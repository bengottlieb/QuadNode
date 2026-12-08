import Foundation
import QuadModels

/// The owner's side of one move (`MoveBook.owned`).
struct OwnedMove {
	let moveID: UUID
	let sessionID: String
	let recipient: String
	let recipientName: String
	var isCloud: Bool
	var snapshot: (any SessionMoveSnapshot)?
	/// Where the bytes start (the receiver's existing copy), the receiver's acked offset, and what was sent.
	var start: UInt64 = 0
	var acked: UInt64 = 0
	var sent: UInt64 = 0
	var lastProgress = ContinuousClock.now
	var lastRenewal = ContinuousClock.now
	var pump: Task<Void, Never>?
	/// Through iCloud: chunk records written and not yet deleted (name → end offset).
	var cloudChunks: [String: UInt64] = [:]
	/// Whether the one empty chunk of a move with nothing new went out.
	var sentEmpty = false
	/// `received` is being handled (one commit, however often it comes).
	var isCommitting = false
}

/// The receiver's side of one move (`MoveBook.receiving`).
struct ReceivingMove {
	let owner: String
	var isCloud: Bool
	var existing: SessionMoveCopy?
	var sink: (any SessionMoveSink)?
	/// The next byte expected (in the owner's file), what was written, and the snapshot's size once known.
	var accepted: UInt64 = 0
	var written: UInt64 = 0
	var total: UInt64?
	/// Through iCloud: chunks that arrived ahead of `accepted`, by offset.
	var held: [UInt64: SessionMoveChunk] = [:]
	/// Sink operations, one at a time.
	var writes: Task<Void, Never>?
	/// The verified whole file's SHA-256, once every byte arrived; `received` repeats while no commit comes.
	var sha256: String?
	var lastProgress = ContinuousClock.now
	var awaitingCommitSince: ContinuousClock.Instant?
	var isInstalling = false
}

/// How a move ended on the owner, kept for repeats (`MoveBook.ended`).
enum MoveEnd: Hashable {
	case moved
	case aborted(String)
}

/// `NodeLink`'s move bookkeeping (`NodeLink.moves`).
struct MoveBook {
	static let endedLimit = 64

	var owned: [UUID: OwnedMove] = [:]
	var receiving: [UUID: ReceivingMove] = [:]
	private(set) var ended: [UUID: MoveEnd] = [:]
	private var endedOrder: [UUID] = []
	/// Checks leases and stalls while any move is under way.
	var ticker: Task<Void, Never>?
	/// Steps sent over the local network go out in order; mark writes and clears run one at a time, in order.
	var sends: Task<Void, Never>?
	var markOperations: Task<Void, Never>?
	var removedLeftovers = false

	mutating func end(_ id: UUID, as end: MoveEnd) {
		guard ended.updateValue(end, forKey: id) == nil else { return }
		endedOrder.append(id)
		if endedOrder.count > Self.endedLimit { ended[endedOrder.removeFirst()] = nil }
	}
}
