import Foundation
import QuadModels

/// A move as the receiver (docs/protocol.md §9): `prepareMove` asks the owner of a followed session (with the size
/// of this node's own copy, if any); the offer waits for the user; `confirmMove` opens the app's sink and sends
/// `start`. An offer whose prefix hash doesn't match this node's copy is shown blocked. Once every byte arrived and was
/// verified (`NodeLink+MoveReceiving.swift`), `commit` installs it, `installed` goes back, and the app resumes it.
/// Without progress for `stallTimeout` (`cloudStallTimeout` through iCloud) the move is called off; while waiting for
/// `commit`, `received` is sent again instead, for up to `commitWait`.
extension NodeLink {
	/// Asks the owner of the followed session `key` whether it can move here; the answer shows in `incomingMoves` under
	/// the id returned.
	@discardableResult public func prepareMove(_ key: TranscriptFollowKey) -> UUID {
		let id = UUID()
		incomingMoves[id] = IncomingMove(moveID: id, ownerNodeID: key.nodeID, sessionID: key.sessionID, status: .preparing)
		guard let moveReceiver else {
			incomingMoves[id]?.status = .failed(reason: SessionMoveText.notMovable)
			return id
		}
		let route = route(to: key.nodeID)
		guard canReach(key.nodeID) else {
			incomingMoves[id]?.status = .failed(reason: SessionMoveText.unreachable)
			return id
		}
		moves.receiving[id] = ReceivingMove(owner: key.nodeID, isCloud: route.isCloud)
		startMoveTicker()
		Task { [weak self] in
			let existing = await moveReceiver.existingCopy(of: key.sessionID)
			guard let self, moves.receiving[id] != nil else { return }
			moves.receiving[id]?.existing = existing
			moves.receiving[id]?.lastProgress = .now
			sendMove(.prepare(existingSize: existing?.size), id: id, session: key.sessionID, to: key.nodeID, throughICloud: route.isCloud)
		}
		return id
	}

	/// The user confirmed an available offer: opens the sink, then asks the owner to start.
	public func confirmMove(_ id: UUID) {
		guard let move = incomingMoves[id], case .offered(let offer) = move.status, offer.availability == .available, let receiving = moves.receiving[id], let moveReceiver else { return }
		let start = receiving.existing?.size ?? 0
		incomingMoves[id]?.status = .transferring(received: 0, total: offer.size - min(start, offer.size))
		moves.receiving[id]?.accepted = start
		moves.receiving[id]?.written = start
		moves.receiving[id]?.lastProgress = .now
		Task { [weak self] in
			guard let sink = try? await moveReceiver.openSink(for: move, existing: receiving.existing) else {
				self?.failIncomingMove(id, reason: SessionMoveText.couldNotWrite, notifying: false)
				return
			}
			guard let self, moves.receiving[id] != nil else { return await sink.discard() }
			moves.receiving[id]?.sink = sink
			sendMove(.start(existing: receiving.existing), id: id, session: move.sessionID, to: move.ownerNodeID, throughICloud: receiving.isCloud)
		}
	}

	/// Calls the move off (until installing has begun), telling the owner once it was asked to start; a move that
	/// ended is forgotten.
	public func cancelMove(_ id: UUID) {
		guard let move = incomingMoves[id] else { return }
		guard !move.isFinished else {
			incomingMoves[id] = nil
			return
		}
		guard moves.receiving[id]?.isInstalling != true else { return }
		let started = switch move.status {
		case .preparing, .offered: false
		default: true
		}
		failIncomingMove(id, reason: SessionMoveText.cancelled, notifying: started)
		incomingMoves[id] = nil
	}

	func receiveOffer(_ move: SessionMove, offer: SessionMoveOffer, via origin: NodeOrigin) {
		let id = move.moveID
		guard let receiving = moves.receiving[id], receiving.owner == move.senderNodeID, incomingMoves[id]?.status == .preparing else { return }
		var offer = offer
		if let existing = receiving.existing, offer.prefixSHA256 != existing.sha256 { offer.availability = .blocked(reason: SessionMoveText.differentCopy) }
		moves.receiving[id]?.isCloud = origin.isCloud
		incomingMoves[id]?.offer = offer
		incomingMoves[id]?.status = .offered(offer)
	}
}
