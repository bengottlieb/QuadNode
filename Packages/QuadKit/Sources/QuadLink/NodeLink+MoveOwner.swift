import Foundation
import QuadModels

/// A move as the session's owner, up to sending (docs/protocol.md §9). It's possible only when control is allowed,
/// the receiver has a live served follow of the session, no move or takeover of it is under way, the app's
/// `moveAvailability` says available, and what would move fits the route's cap. `prepare` gets an offer and marks
/// nothing. `start` marks the session pending first (the guard refuses prompts from then on), checks everything again,
/// takes a snapshot, checks the receiver's copy is an exact prefix of it, and starts sending (`NodeLink+MoveSending.swift`).
extension NodeLink {
	func answerPrepare(_ move: SessionMove, existingSize: UInt64?, via origin: NodeOrigin) {
		guard moves.owned[move.moveID] == nil, moves.ended[move.moveID] == nil else { return }
		Task { [weak self] in
			guard let self else { return }
			var offer = await moveOwner?.moveOffer(for: move.sessionID, existingSize: existingSize) ?? SessionMoveOffer(availability: .blocked(reason: SessionMoveText.notMovable), size: 0)
			let bytes = offer.size - min(existingSize ?? 0, offer.size)
			if let reason = moveBlocker(move.sessionID, requester: move.senderNodeID) ?? capBlocker(bytes: bytes, throughICloud: origin.isCloud) {
				offer.availability = .blocked(reason: reason)
			}
			sendMove(.offer(offer), id: move.moveID, session: move.sessionID, to: move.senderNodeID, throughICloud: origin.isCloud)
		}
	}

	func startOwnedMove(_ move: SessionMove, existing: SessionMoveCopy?, via origin: NodeOrigin) {
		let id = move.moveID
		guard moves.owned[id] == nil, moves.ended[id] == nil else { return }
		if let reason = moveBlocker(move.sessionID, requester: move.senderNodeID) ?? (moveOwner == nil ? SessionMoveText.notMovable : nil) {
			moves.end(id, as: .aborted(reason))
			sendMove(.abort(reason: reason), id: id, session: move.sessionID, to: move.senderNodeID, throughICloud: origin.isCloud)
			return
		}
		control.takingOver[move.sessionID] = id
		moves.owned[id] = OwnedMove(moveID: id, sessionID: move.sessionID, recipient: move.senderNodeID, recipientName: nodeName(move.senderNodeID), isCloud: origin.isCloud)
		outgoingMoves[move.sessionID] = OutgoingMove(moveID: id, recipientNodeID: move.senderNodeID, status: .starting)
		startMoveTicker()
		Task { [weak self] in await self?.prepareOwnedMove(id, existing: existing) }
	}

	private func prepareOwnedMove(_ id: UUID, existing: SessionMoveCopy?) async {
		guard let owned = moves.owned[id], let moveOwner else { return }
		let pending = mark(owned, .pending, size: 0)
		let marked = await queueMarkOperation { (try? await moveOwner.writeMovedMark(pending, for: owned.sessionID)) != nil }.value
		guard moves.owned[id] != nil else { return }
		guard marked else { return endOwnedMove(id, as: .aborted(SessionMoveText.couldNotMark), notifying: true) }
		if let reason = moveBlocker(owned.sessionID, requester: owned.recipient, moving: id) ?? availabilityBlocker(owned.sessionID) {
			return endOwnedMove(id, as: .aborted(reason), notifying: true)
		}
		guard let snapshot = try? await moveOwner.openMoveSnapshot(of: owned.sessionID) else { return endOwnedMove(id, as: .aborted(SessionMoveText.couldNotRead), notifying: true) }
		let start = existing?.size ?? 0
		if let existing, (try? await snapshot.sha256(ofFirst: existing.size)) != existing.sha256 {
			return endOwnedMove(id, as: .aborted(SessionMoveText.differentCopy), notifying: true)
		}
		guard moves.owned[id] != nil else { return }
		if let reason = capBlocker(bytes: snapshot.size - min(start, snapshot.size), throughICloud: owned.isCloud) {
			return endOwnedMove(id, as: .aborted(reason), notifying: true)
		}
		let sized = mark(owned, .pending, size: snapshot.size)
		queueMarkOperation { (try? await moveOwner.writeMovedMark(sized, for: owned.sessionID)) != nil }
		moves.owned[id]?.snapshot = snapshot
		moves.owned[id]?.start = start
		moves.owned[id]?.acked = start
		moves.owned[id]?.sent = start
		moves.owned[id]?.lastProgress = .now
		moves.owned[id]?.lastRenewal = .now
		outgoingMoves[owned.sessionID]?.status = .transferring
		pumpMove(id)
	}

	/// Ends the move here: one called off clears the mark (after any write queued before), tells the receiver why when
	/// `notifying`, and deletes its chunk records; either way it's remembered for repeats.
	func endOwnedMove(_ id: UUID, as end: MoveEnd, notifying: Bool) {
		guard let owned = moves.owned.removeValue(forKey: id) else { return }
		owned.pump?.cancel()
		moves.end(id, as: end)
		if control.takingOver[owned.sessionID] == id { control.takingOver[owned.sessionID] = nil }
		if outgoingMoves[owned.sessionID]?.moveID == id { outgoingMoves[owned.sessionID] = nil }
		cloudDelete(Array(owned.cloudChunks.keys))
		guard case .aborted(let reason) = end else { return }
		if notifying { sendMove(.abort(reason: reason), id: id, session: owned.sessionID, to: owned.recipient, throughICloud: owned.isCloud) }
		if let moveOwner {
			queueMarkOperation {
				await moveOwner.clearMovedMark(for: owned.sessionID, moveID: id)
				return true
			}
		}
	}
}
