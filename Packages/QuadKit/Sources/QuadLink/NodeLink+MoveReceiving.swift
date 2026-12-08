import Foundation
import QuadModels

/// A move's bytes arriving at the receiver (docs/protocol.md §9). A chunk that continues what was accepted goes
/// to the sink (one write at a time) and is acked once written; an earlier one is a repeat and ignored; a later one is
/// held through iCloud (records arrive in any order) or, over the local network, answered with an ack of where this node
/// stands so the owner sends again from there. After the last byte the sink's SHA-256 of the whole file goes back as
/// `received`.
extension NodeLink {
	func receive(_ chunk: SessionMoveChunk, from sender: String) {
		let id = chunk.moveID
		guard var receiving = moves.receiving[id], receiving.owner == sender, receiving.sink != nil, receiving.sha256 == nil, case .transferring? = incomingMoves[id]?.status else { return }
		guard receiving.total ?? chunk.totalSize == chunk.totalSize, chunk.totalSize >= receiving.existing?.size ?? 0 else {
			return failIncomingMove(id, reason: SessionMoveText.mismatch, notifying: true)
		}
		receiving.total = chunk.totalSize
		if chunk.offset > receiving.accepted {
			if receiving.isCloud { receiving.held[chunk.offset] = chunk }
			moves.receiving[id] = receiving
			if !receiving.isCloud { sendAck(id, offset: receiving.accepted) }
			return
		}
		moves.receiving[id] = receiving
		guard chunk.offset == receiving.accepted else { return }
		accept(chunk)
		while let accepted = moves.receiving[id]?.accepted, let next = moves.receiving[id]?.held.removeValue(forKey: accepted) {
			accept(next)
		}
	}

	private func accept(_ chunk: SessionMoveChunk) {
		let id = chunk.moveID
		guard let receiving = moves.receiving[id], let sink = receiving.sink else { return }
		guard let bytes = try? chunk.bytes(), chunk.offset + UInt64(bytes.count) <= chunk.totalSize else {
			return failIncomingMove(id, reason: SessionMoveText.mismatch, notifying: true)
		}
		let end = chunk.offset + UInt64(bytes.count)
		let isLast = end == chunk.totalSize
		guard !bytes.isEmpty || isLast else { return }
		moves.receiving[id]?.accepted = end
		let previous = receiving.writes
		moves.receiving[id]?.writes = Task { [weak self] in
			await previous?.value
			guard self?.moves.receiving[id] != nil else { return }
			do {
				if !bytes.isEmpty { try await sink.append(bytes) }
			} catch {
				self?.failIncomingMove(id, reason: SessionMoveText.couldNotWrite, notifying: true)
				return
			}
			await self?.written(id, through: end, isLast: isLast)
		}
	}

	private func written(_ id: UUID, through end: UInt64, isLast: Bool) async {
		guard let receiving = moves.receiving[id], let sink = receiving.sink else { return }
		let start = receiving.existing?.size ?? 0
		moves.receiving[id]?.written = end
		moves.receiving[id]?.lastProgress = .now
		incomingMoves[id]?.status = .transferring(received: end - start, total: (receiving.total ?? end) - start)
		guard isLast else { return sendAck(id, offset: end) }
		guard let sha256 = try? await sink.finish() else { return failIncomingMove(id, reason: SessionMoveText.couldNotWrite, notifying: true) }
		guard moves.receiving[id] != nil else { return }
		moves.receiving[id]?.sha256 = sha256
		moves.receiving[id]?.awaitingCommitSince = .now
		incomingMoves[id]?.status = .installing
		sendReceived(id)
	}

	private func sendAck(_ id: UUID, offset: UInt64) {
		guard let receiving = moves.receiving[id], let move = incomingMoves[id] else { return }
		sendMove(.ack(offset: offset), id: id, session: move.sessionID, to: receiving.owner, throughICloud: receiving.isCloud)
	}

	private func sendReceived(_ id: UUID) {
		guard let receiving = moves.receiving[id], let sha256 = receiving.sha256, let move = incomingMoves[id] else { return }
		sendMove(.received(sha256: sha256), id: id, session: move.sessionID, to: receiving.owner, throughICloud: receiving.isCloud)
	}

	/// Calls off a move that hasn't progressed for its route's stall timeout; one waiting for `commit` sends `received`
	/// again instead, until `commitWait` has passed.
	func checkIncomingStalls() {
		let settings = followSettings.move
		let now = ContinuousClock.now
		for (id, receiving) in moves.receiving where !receiving.isInstalling {
			let stall = receiving.isCloud ? settings.cloudStallTimeout : settings.stallTimeout
			switch incomingMoves[id]?.status {
			case .preparing?, .transferring?:
				if now - receiving.lastProgress > stall { failIncomingMove(id, reason: SessionMoveText.stalled, notifying: true) }
			case .installing?:
				if let since = receiving.awaitingCommitSince, now - since > settings.commitWait {
					failIncomingMove(id, reason: SessionMoveText.stalled, notifying: true)
				} else if now - receiving.lastProgress > stall {
					moves.receiving[id]?.lastProgress = now
					sendReceived(id)
				}
			default:
				break
			}
		}
	}
}
