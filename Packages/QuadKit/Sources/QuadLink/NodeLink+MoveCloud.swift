import Foundation
import QuadModels

/// Moves through iCloud (docs/protocol.md §9, docs/protocol.md §8). Each node keeps one `move` request record per
/// move it takes part in, rewritten with each step it sends (`move.<hash(sender, recipient, moveID)>`); the owner writes
/// each chunk as a `moveChunk` transfer record (`moveChunk.<moveID>.<offset>`), deleted once acked or when the move ends.
/// The receiver fetches the transfer zone every round while bytes are due (`fetchTransfersIfNeeded`). A node's move
/// records go once the move ended here and they're older than `cloudLifetime`, so the other node has read them.
extension NodeLink {
	func cloudSendMove(_ move: SessionMove, data: Data) {
		let name = NodeCloudMessage.name(.move, from: move.senderNodeID, to: move.recipientNodeID, move: move.moveID)
		cloudSave(NodeCloudMessage(kind: .move, name: name, senderNodeID: move.senderNodeID, recipientNodeID: move.recipientNodeID, sessionID: move.sessionID, payload: data))
	}

	/// Writes the chunk record; false (sending stops) when iCloud is off.
	func cloudSaveMoveChunk(_ chunk: SessionMoveChunk, data: Data, end: UInt64, for owned: OwnedMove) -> Bool {
		guard let node else { return false }
		let name = NodeCloudMessage.name(moveChunk: chunk.moveID, offset: chunk.offset)
		guard cloudSave(NodeCloudMessage(kind: .moveChunk, name: name, senderNodeID: node.id, recipientNodeID: owned.recipient, sessionID: owned.sessionID, payload: data)) else { return false }
		moves.owned[chunk.moveID]?.cloudChunks[name] = end
		return true
	}

	func receiveCloudMove(_ message: NodeCloudMessage) {
		guard let move = try? SessionMove.decode(message.payload), move.senderNodeID == message.senderNodeID else { return }
		receive(move, via: .cloud)
	}

	/// Chunk records addressed to this node, in offset order.
	func receiveCloudMoveChunks(_ messages: [NodeCloudMessage]) {
		let chunks = messages.compactMap { message in (try? SessionMoveChunk.decode(message.payload)).map { (message.senderNodeID, $0) } }
		for (sender, chunk) in chunks.sorted(by: { $0.1.offset < $1.1.offset }) {
			receive(chunk, from: sender)
		}
	}

	/// Whether a transfer record is a chunk of a move this node is receiving (so it isn't a leftover, however old).
	func isIncomingMoveChunk(_ message: NodeCloudMessage) -> Bool {
		let parts = message.name.split(separator: ".")
		guard message.kind == .moveChunk, parts.count == 3, let id = UUID(uuidString: String(parts[1])) else { return false }
		return moves.receiving[id] != nil
	}

	/// Whether this node is receiving a move's bytes through iCloud.
	var hasIncomingCloudMove: Bool {
		moves.receiving.values.contains { $0.isCloud && $0.sink != nil && $0.sha256 == nil }
	}

	/// Whether this node takes part in a move through iCloud (so requests are fetched often).
	var hasCloudMove: Bool {
		moves.receiving.values.contains(where: \.isCloud) || moves.owned.values.contains(where: \.isCloud)
	}

	/// Deletes this node's move records of moves that ended here, once they're older than `cloudLifetime`.
	func sweepMoveRecords(now: Date = .now) {
		let done = cloudLink.own.values.filter { message in
			guard message.kind == .move, now.timeIntervalSince(message.updatedAt) > followSettings.cloudLifetime, let move = try? SessionMove.decode(message.payload) else { return false }
			return moves.owned[move.moveID] == nil && moves.receiving[move.moveID] == nil
		}
		cloudDelete(done.map(\.name))
	}
}
