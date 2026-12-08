import Foundation
import QuadModels

/// A move of another node's session to this node, as the receiver sees it (`NodeLink.incomingMoves`).
public struct IncomingMove: Sendable, Hashable {
	public enum Status: Sendable, Hashable {
		/// `prepare` sent; waiting for the owner's offer.
		case preparing
		/// The owner answered; waiting for the user (`NodeLink.confirmMove`). A blocked offer can't be confirmed.
		case offered(SessionMoveOffer)
		/// Bytes arriving: `received` of `total` (both count only what moves, not an existing copy).
		case transferring(received: UInt64, total: UInt64)
		/// Every byte arrived and was verified; waiting for the owner's `commit`, then installing.
		case installing
		/// Installed here (and resumed).
		case done
		case failed(reason: String)
	}

	public let moveID: UUID
	public let ownerNodeID: String
	public let sessionID: String
	/// The owner's offer, once it came.
	public internal(set) var offer: SessionMoveOffer?
	public internal(set) var status: Status

	public var isFinished: Bool {
		switch status {
		case .done, .failed: true
		default: false
		}
	}
}

/// A move of one of this node's sessions to another node, as the owner sees it (`NodeLink.outgoingMoves`, by
/// session id), from the receiver's `start` until it's moved or off.
public struct OutgoingMove: Sendable, Hashable {
	public enum Status: Sendable, Hashable {
		/// Marking it pending and checking again.
		case starting
		case transferring
		/// Given up here (mark committed, hosted session stopped); waiting for the receiver to install it.
		case committed
	}

	public let moveID: UUID
	public let recipientNodeID: String
	public internal(set) var status: Status
}
