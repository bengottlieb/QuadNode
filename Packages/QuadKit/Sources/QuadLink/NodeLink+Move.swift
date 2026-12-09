import Foundation
import QuadModels

/// Moving a session to another node (docs/protocol.md §9): prepare → offer → start → chunks + acks → received →
/// commit → installed, or abort either way; every step is idempotent by move id. It runs in both directions: the owner
/// is whoever holds the session now, so a reclaim is the same protocol started by the node it left. A move keeps the
/// route it started on (Nearby messages, or iCloud records: `NodeLink+MoveCloud.swift`), and answers go back the way
/// they came. Owner: `NodeLink+MoveEligibility.swift`, `+MoveOwner`, `+MoveSending`, `+MoveHandOver`; receiver:
/// `+MoveReceiver`, `+MoveReceiving`, `+MoveInstall`. The app's side: `Move/SessionMoveSeams.swift`.
extension NodeLink {
	func receive(_ move: SessionMove, via origin: NodeOrigin) {
		guard let node, move.recipientNodeID == node.id, move.senderNodeID != node.id, !ignoredNodeIDs.contains(move.senderNodeID) else { return }
		if case .nearby(let peer) = origin, nodeByPeer.updateValue(move.senderNodeID, forKey: peer.id) != move.senderNodeID { updateFollowRoutes() }
		switch move.step {
		case .start, .ack, .received, .installed:
			// A move this node called off answers anything more with why.
			if case .aborted(let reason)? = moves.ended[move.moveID] {
				sendMove(.abort(reason: reason), id: move.moveID, session: move.sessionID, to: move.senderNodeID, throughICloud: origin.isCloud)
				return
			}
		default:
			break
		}
		switch move.step {
		case .prepare(let existingSize): answerPrepare(move, existingSize: existingSize, via: origin)
		case .start(let existing): startOwnedMove(move, existing: existing, via: origin)
		case .ack(let offset): receiveAck(move, offset: offset)
		case .received(let sha256): receiveReceived(move, sha256: sha256)
		case .installed: receiveInstalled(move)
		case .offer(let offer): receiveOffer(move, offer: offer, via: origin)
		case .commit: receiveCommit(move)
		case .abort(let reason): receiveAbort(move, reason: reason)
		case .unknown: break
		}
	}

	/// Sends one step to `nodeID`: over the local network in order with the other steps, or as this node's move record.
	func sendMove(_ step: SessionMove.Step, id: UUID, session: String, to nodeID: String, throughICloud: Bool) {
		guard let node else { return }
		let move = SessionMove(moveID: id, senderNodeID: node.id, recipientNodeID: nodeID, sessionID: session, step: step)
		guard let data = try? move.encoded() else { return }
		guard !throughICloud else {
			cloudSendMove(move, data: data)
			return
		}
		let previous = moves.sends
		moves.sends = Task { [weak self] in
			await previous?.value
			await self?.send(SessionMoveMessage(move: data), to: nodeID)
		}
	}

	/// Runs `operation` (writing or clearing a moved mark) after every one queued before it; its result is the task's.
	@discardableResult func queueMarkOperation(_ operation: @escaping @MainActor () async -> Bool) -> Task<Bool, Never> {
		let previous = moves.markOperations
		let task = Task { @MainActor in
			await previous?.value
			return await operation()
		}
		moves.markOperations = Task { _ = await task.value }
		return task
	}

	/// Checks the owner's leases and the receiver's stalls every `MoveSettings.tick` while any move is under way.
	func startMoveTicker() {
		guard moves.ticker == nil else { return }
		let tick = followSettings.move.tick
		moves.ticker = Task { [weak self] in
			while !Task.isCancelled {
				do { try await Task.sleep(for: tick) } catch { return }
				guard let self else { return }
				checkLeases()
				checkIncomingStalls()
				if moves.owned.isEmpty, moves.receiving.isEmpty {
					moves.ticker = nil
					return
				}
			}
		}
	}

	/// Once per launch, before any move arrives: the receiver deletes the temporary files of earlier launches.
	func removeLeftoverMoveParts() {
		guard !moves.removedLeftovers, let moveReceiver, moves.receiving.isEmpty else { return }
		moves.removedLeftovers = true
		Task { await moveReceiver.removeLeftoverParts() }
	}

	/// Another node's name as it last published it, for the moved mark.
	func nodeName(_ nodeID: String) -> String {
		remoteNodes[nodeID]?.snapshot.node.name ?? cloudNodes[nodeID]?.snapshot.node.name ?? ""
	}
}
