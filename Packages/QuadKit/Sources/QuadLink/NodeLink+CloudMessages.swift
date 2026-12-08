import Foundation
import QuadModels

/// Node-to-node records fetched from iCloud (docs/protocol.md §8). Only records addressed to this node are acted on, by
/// the same handlers as Nearby's messages. This node's own records that it no longer tracks are leftovers (an earlier
/// launch, a lost delete) and are deleted; anyone's records older than `cloudStaleAge` are deleted too, and so are
/// transfer records addressed to this node that it has no use for once they're older than a follow's lifetime.
extension NodeLink {
	func receive(_ messages: [NodeCloudMessage]) {
		guard let node, cloudRun != nil else { return }
		var leftovers: [NodeCloudMessage.ID] = []
		var chunks: [TranscriptChunk] = []
		var moveChunks: [NodeCloudMessage] = []
		for message in messages {
			let age = Date.now.timeIntervalSince(message.updatedAt)
			if message.senderNodeID == node.id {
				if cloudLink.own[message.name] == nil { leftovers.append(message.id) }
			} else if age > followSettings.cloudStaleAge {
				leftovers.append(message.id)
			} else if message.recipientNodeID == node.id {
				let key = TranscriptFollowKey(nodeID: message.senderNodeID, sessionID: message.sessionID)
				if message.kind.isTransfer, followedTranscripts[key] == nil, !isIncomingMoveChunk(message), age > followSettings.cloudLifetime { leftovers.append(message.id) }
				if message.kind == .chunk, let chunk = try? TranscriptChunk.decode(message.payload), chunk.ownerNodeID == message.senderNodeID { chunks.append(chunk) }
				if message.kind == .moveChunk { moveChunks.append(message) }
				receive(message)
			}
		}
		deleteCloudRecords(leftovers)
		for chunk in chunks.sorted(by: { $0.startLine < $1.startLine }) {
			receive(chunk, holdingGaps: true)
		}
		receiveCloudMoveChunks(moveChunks)
	}

	/// One record addressed to this node from another (chunks are handled together, in line or byte order).
	private func receive(_ message: NodeCloudMessage) {
		let sender = message.senderNodeID
		switch message.kind {
		case .follow:
			guard let follow = try? TranscriptFollow.decode(message.payload), follow.followerNodeID == sender else { return }
			receive(follow, via: .cloud)
		case .feedHead:
			receiveFeedHead(message)
		case .unavailable:
			guard let unavailable = try? TranscriptUnavailable.decode(message.payload), unavailable.ownerNodeID == sender else { return }
			receive(unavailable)
		case .command:
			guard let command = try? SessionCommand.decode(message.payload), command.senderNodeID == sender else { return }
			receive(command, via: .cloud)
		case .commandResult:
			guard let result = try? SessionCommandResult.decode(message.payload) else { return }
			receive(result)
			// Answered: the command record has done its job.
			cloudDelete([NodeCloudMessage.name(.command, command: result.commandID)])
		case .liveState:
			receiveCloudLiveState(message)
		case .move:
			receiveCloudMove(message)
		case .chunk, .moveChunk:
			break
		}
	}

	/// Deleted records: a follower's marker gone ends the follow served through iCloud; a command gone (its sender has
	/// the answer) lets the result go. A record of this node deleted by another is forgotten.
	func receiveDeletions(_ ids: [NodeCloudMessage.ID]) {
		guard let node, cloudRun != nil else { return }
		for id in ids where !id.isTransfer {
			cloudLink.own[id.name] = nil
			if id.name.hasPrefix(NodeCloudMessage.Kind.follow.rawValue + ".") {
				let ended = servedFollows.filter { key, served in
					served.isCloud && NodeCloudMessage.name(.follow, from: key.follower, to: node.id, session: key.session) == id.name
				}
				for key in ended.keys { endServing(key) }
				if !ended.isEmpty { servedFollowsChanged() }
			} else if id.name.hasPrefix(NodeCloudMessage.Kind.command.rawValue + "."), let commandID = UUID(uuidString: String(id.name.dropFirst(NodeCloudMessage.Kind.command.rawValue.count + 1))) {
				cloudDelete([NodeCloudMessage.name(.commandResult, command: commandID)])
			}
		}
	}
}
