import Foundation
import QuadModels

/// Handing a moved session over, as its owner (docs/protocol.md §9). `received`: the receiver's SHA-256 must be
/// the snapshot's and the transcript must not have grown since; then the mark is committed, this node's hosted session
/// stopped, the chunk records deleted and `commit` sent (again for a repeated `received`). `installed`: the mark says
/// moved and the session is no longer published.
extension NodeLink {
	func receiveReceived(_ move: SessionMove, sha256: String) {
		let id = move.moveID
		guard let owned = moves.owned[id], owned.recipient == move.senderNodeID, let snapshot = owned.snapshot else { return }
		if outgoingMoves[owned.sessionID]?.status == .committed {
			sendMove(.commit, id: id, session: owned.sessionID, to: owned.recipient, throughICloud: owned.isCloud)
			return
		}
		guard !owned.isCommitting else { return }
		guard sha256 == snapshot.sha256 else { return endOwnedMove(id, as: .aborted(SessionMoveText.mismatch), notifying: true) }
		moves.owned[id]?.isCommitting = true
		owned.pump?.cancel()
		Task { [weak self] in await self?.commitOwnedMove(id) }
	}

	private func commitOwnedMove(_ id: UUID) async {
		guard let owned = moves.owned[id], let snapshot = owned.snapshot, let moveOwner else { return }
		guard await !snapshot.hasGrown() else { return endOwnedMove(id, as: .aborted(SessionMoveText.changed), notifying: true) }
		guard moves.owned[id] != nil else { return }
		let committed = mark(owned, .committed, size: snapshot.size)
		let marked = await queueMarkOperation { (try? await moveOwner.writeMovedMark(committed, for: owned.sessionID)) != nil }.value
		guard moves.owned[id] != nil else { return }
		guard marked else { return endOwnedMove(id, as: .aborted(SessionMoveText.couldNotMark), notifying: true) }
		await moveOwner.stopHostedSession(owned.sessionID)
		guard moves.owned[id] != nil else { return }
		outgoingMoves[owned.sessionID]?.status = .committed
		// The receiver has every byte: no chunk record is needed any more.
		if let names = moves.owned[id]?.cloudChunks.keys, !names.isEmpty {
			moves.owned[id]?.cloudChunks = [:]
			cloudDelete(Array(names))
		}
		sendMove(.commit, id: id, session: owned.sessionID, to: owned.recipient, throughICloud: owned.isCloud)
	}

	func receiveInstalled(_ move: SessionMove) {
		let id = move.moveID
		guard let owned = moves.owned[id], owned.recipient == move.senderNodeID, outgoingMoves[owned.sessionID]?.status == .committed, let moveOwner, let size = owned.snapshot?.size else { return }
		endOwnedMove(id, as: .moved, notifying: false)
		let moved = mark(owned, .moved, size: size)
		queueMarkOperation {
			try? await moveOwner.writeMovedMark(moved, for: owned.sessionID)
			moveOwner.unpublishMovedSession(owned.sessionID)
			return true
		}
	}
}
