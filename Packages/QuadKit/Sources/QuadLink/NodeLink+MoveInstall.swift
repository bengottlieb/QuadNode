import Foundation
import QuadModels

/// Finishing a move as the receiver (docs/protocol.md §9): `commit` installs the verified transcript through the
/// app, `installed` goes back (again for a repeated `commit`) and the app resumes it; an install that fails calls the
/// move off with its reason. An `abort` from the owner ends the move here unless installing has begun.
extension NodeLink {
	func receiveCommit(_ move: SessionMove) {
		let id = move.moveID
		guard let incoming = incomingMoves[id], incoming.ownerNodeID == move.senderNodeID else { return }
		if incoming.status == .done {
			sendMove(.installed, id: id, session: incoming.sessionID, to: incoming.ownerNodeID, throughICloud: route(to: incoming.ownerNodeID).isCloud)
			return
		}
		guard let receiving = moves.receiving[id], receiving.sha256 != nil, !receiving.isInstalling, let sink = receiving.sink, let moveReceiver else { return }
		moves.receiving[id]?.isInstalling = true
		Task { [weak self] in
			do {
				try await moveReceiver.install(incoming, from: sink)
			} catch {
				self?.moves.receiving[id]?.isInstalling = false
				self?.failIncomingMove(id, reason: error.localizedDescription, notifying: true)
				return
			}
			guard let self else { return }
			moves.receiving[id] = nil
			sendMove(.installed, id: id, session: incoming.sessionID, to: incoming.ownerNodeID, throughICloud: receiving.isCloud)
			incomingMoves[id]?.status = .done
			await moveReceiver.resume(incoming)
		}
	}

	/// The owner or the receiver called the move off (`.abort`).
	func receiveAbort(_ move: SessionMove, reason: String) {
		let id = move.moveID
		if let owned = moves.owned[id], owned.recipient == move.senderNodeID {
			endOwnedMove(id, as: .aborted(reason), notifying: false)
		} else if let receiving = moves.receiving[id], receiving.owner == move.senderNodeID, !receiving.isInstalling {
			failIncomingMove(id, reason: reason, notifying: false)
		}
	}

	/// Ends the move here as failed: tells the owner when `notifying`, and discards the sink after its pending writes.
	func failIncomingMove(_ id: UUID, reason: String, notifying: Bool) {
		guard let receiving = moves.receiving.removeValue(forKey: id) else { return }
		if notifying, let move = incomingMoves[id] { sendMove(.abort(reason: reason), id: id, session: move.sessionID, to: receiving.owner, throughICloud: receiving.isCloud) }
		incomingMoves[id]?.status = .failed(reason: reason)
		guard let sink = receiving.sink else { return }
		let writes = receiving.writes
		Task {
			await writes?.value
			await sink.discard()
		}
	}
}
