import Foundation
import QuadModels

/// Sending a move's bytes, as the owner (docs/protocol.md §9). Chunks go out while the window allows
/// (`MoveSettings.nearbyWindow` bytes, or `cloudWindow` records, ahead of the receiver's ack); each ack moves the window,
/// deletes acked chunk records and renews the pending mark's lease. Over the local network, an ack that doesn't move
/// while bytes past it were sent means a chunk was lost: sending starts again from it. Without an ack for `lease`, the
/// move is called off and the mark cleared. Finishing: `NodeLink+MoveHandOver.swift`.
extension NodeLink {
	func pumpMove(_ id: UUID) {
		guard let owned = moves.owned[id], owned.pump == nil, owned.snapshot != nil else { return }
		moves.owned[id]?.pump = Task { [weak self] in
			while let self, !Task.isCancelled, canSendMore(id) {
				guard await sendNextChunk(id) else { break }
			}
			self?.moves.owned[id]?.pump = nil
		}
	}

	private func canSendMore(_ id: UUID) -> Bool {
		guard let owned = moves.owned[id], let size = owned.snapshot?.size, !owned.isCommitting else { return false }
		if owned.sent >= size { return size == owned.start && !owned.sentEmpty }
		return owned.isCloud ? owned.cloudChunks.count < followSettings.move.cloudWindow : owned.sent - owned.acked < followSettings.move.nearbyWindow
	}

	/// False when sending should stop (the move ended, or the chunk couldn't go out).
	private func sendNextChunk(_ id: UUID) async -> Bool {
		guard let owned = moves.owned[id], let snapshot = owned.snapshot else { return false }
		let offset = owned.sent
		let count = Int(min(UInt64(owned.isCloud ? SessionMoveChunk.cloudRawBytes : SessionMoveChunk.nearbyRawBytes), snapshot.size - offset))
		guard let bytes = try? await snapshot.read(at: offset, count: count), bytes.count == count else {
			endOwnedMove(id, as: .aborted(SessionMoveText.couldNotRead), notifying: true)
			return false
		}
		guard let current = moves.owned[id] else { return false }
		guard current.sent == offset else { return true }
		let chunk = owned.isCloud ? SessionMoveChunk.cloud(moveID: id, offset: offset, totalSize: snapshot.size, bytes: bytes) : SessionMoveChunk.nearby(moveID: id, offset: offset, totalSize: snapshot.size, bytes: bytes)
		let carried = owned.isCloud ? UInt64((try? chunk.bytes().count) ?? 0) : UInt64(bytes.count)
		guard let data = try? chunk.encoded() else { return false }
		moves.owned[id]?.sent = offset + carried
		if carried == 0 { moves.owned[id]?.sentEmpty = true }
		if owned.isCloud { return cloudSaveMoveChunk(chunk, data: data, end: offset + carried, for: owned) }
		return await send(SessionMoveChunkMessage(chunk: data), to: owned.recipient)
	}

	func receiveAck(_ move: SessionMove, offset: UInt64) {
		let id = move.moveID
		guard var owned = moves.owned[id], owned.recipient == move.senderNodeID, let size = owned.snapshot?.size, offset <= size, !owned.isCommitting else { return }
		if offset > owned.acked {
			owned.acked = offset
			owned.sent = max(owned.sent, offset)
			owned.lastProgress = .now
		} else if !owned.isCloud, offset < owned.sent {
			owned.sent = offset
		}
		let done = owned.cloudChunks.filter { $0.value <= owned.acked }.map(\.key)
		for name in done { owned.cloudChunks[name] = nil }
		moves.owned[id] = owned
		cloudDelete(done)
		renewLeaseIfDue(id)
		pumpMove(id)
	}

	private func renewLeaseIfDue(_ id: UUID) {
		guard let owned = moves.owned[id], let moveOwner, let size = owned.snapshot?.size, ContinuousClock.now - owned.lastRenewal >= followSettings.move.lease / 4 else { return }
		moves.owned[id]?.lastRenewal = .now
		let pending = mark(owned, .pending, size: size)
		queueMarkOperation { (try? await moveOwner.writeMovedMark(pending, for: owned.sessionID)) != nil }
	}

	/// A pending move without an ack for `lease` is called off (and its mark cleared); a committed one has no lease.
	func checkLeases() {
		let lease = followSettings.move.lease
		for (id, owned) in moves.owned where !owned.isCommitting && ContinuousClock.now - owned.lastProgress > lease {
			endOwnedMove(id, as: .aborted(SessionMoveText.leaseExpired), notifying: true)
		}
	}
}
