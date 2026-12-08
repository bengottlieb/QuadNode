import Foundation
import QuadModels

/// Following through iCloud, as the follower (docs/protocol.md §8). The marker is a request record, rewritten when the
/// cursor moves (the ack) and at most every `cloudHeartbeat` otherwise, and deleted to stop. The transcript itself is
/// fetched only on demand: the transfer zone is fetched only while this node has a follow open (or a move coming)
/// through iCloud, when a feed head addressed to it changes and every `cloudTransferPoll` besides
/// (`NodeLink+CloudLoop.swift`).
extension NodeLink {
	/// Whether any follow this node has open goes through iCloud.
	var hasCloudFollow: Bool {
		followedTranscripts.values.contains { $0.isThroughICloud }
	}

	func sendCloudFollow(_ follow: TranscriptFollow) {
		let key = TranscriptFollowKey(nodeID: follow.ownerNodeID, sessionID: follow.sessionID)
		if let last = cloudLink.markers[key], last.cursor == follow.cursor, ContinuousClock.now - last.at < followSettings.cloudHeartbeat { return }
		guard let data = try? follow.encoded() else { return }
		let name = NodeCloudMessage.name(.follow, from: follow.followerNodeID, to: key.nodeID, session: key.sessionID)
		if cloudSave(NodeCloudMessage(kind: .follow, name: name, senderNodeID: follow.followerNodeID, recipientNodeID: key.nodeID, sessionID: key.sessionID, payload: data)) {
			cloudLink.markers[key] = (follow.cursor, .now)
		}
	}

	/// Deletes the follow's marker record, if this node wrote one: the owner stops serving it through iCloud.
	func deleteCloudFollow(_ key: TranscriptFollowKey) {
		guard let node else { return }
		cloudLink.markers[key] = nil
		cloudDelete([NodeCloudMessage.name(.follow, from: node.id, to: key.nodeID, session: key.sessionID)])
	}

	/// A changed feed head for a follow open through iCloud: something new waits in the transfer zone.
	func receiveFeedHead(_ message: NodeCloudMessage) {
		let key = TranscriptFollowKey(nodeID: message.senderNodeID, sessionID: message.sessionID)
		guard followedTranscripts[key]?.isThroughICloud == true, cloudLink.feedHeads[key] != message.updatedAt else { return }
		cloudLink.feedHeads[key] = message.updatedAt
		fetchTransfersIfNeeded()
	}

	/// Whether the transfer zone holds something for this node: a follow is open through iCloud, or a move's bytes are
	/// coming that way (`NodeLink+MoveCloud.swift`).
	var needsTransfers: Bool {
		hasCloudFollow || hasIncomingCloudMove
	}

	/// Fetches the transfer zone, only while `needsTransfers`; one fetch at a time, and one more after it when asked
	/// meanwhile.
	func fetchTransfersIfNeeded() {
		guard let cloud, isCloudStarted, needsTransfers else { return }
		guard cloudLink.transferFetch == nil else {
			cloudLink.transferFetchAgain = true
			return
		}
		cloudLink.transferFetch = Task { [weak self] in
			repeat {
				guard let self, needsTransfers, !Task.isCancelled else { break }
				cloudLink.transferFetchAgain = false
				cloudLink.lastTransferFetch = .now
				await cloud.fetchTransfers()
			} while self?.cloudLink.transferFetchAgain == true
			self?.cloudLink.transferFetch = nil
		}
	}

	/// After a chunk from iCloud was offered to the mirror: one that starts past it is held, and lines added let the
	/// held ones try again.
	func applied(cloudChunk chunk: TranscriptChunk, result: TranscriptMirror.AppendResult, for key: TranscriptFollowKey) {
		guard followedTranscripts[key] != nil else { return }
		switch result {
		case .gap:
			cloudLink.heldChunks[key, default: [:]][chunk.startLine] = chunk
		case .appended:
			guard let held = cloudLink.heldChunks.removeValue(forKey: key) else { return }
			for chunk in held.values.sorted(by: { $0.startLine < $1.startLine }) { receive(chunk, holdingGaps: true) }
		case .unchanged, .rejected:
			break
		}
	}

	/// The newest live state record wins (a fetch delivers records in no particular order).
	func receiveCloudLiveState(_ message: NodeCloudMessage) {
		let key = TranscriptFollowKey(nodeID: message.senderNodeID, sessionID: message.sessionID)
		guard followedTranscripts[key] != nil, message.updatedAt > cloudLink.liveStateTimes[key] ?? .distantPast else { return }
		guard let state = try? SessionLiveState.decode(message.payload), state.ownerNodeID == key.nodeID, state.sessionID == key.sessionID else { return }
		cloudLink.liveStateTimes[key] = message.updatedAt
		receive(state)
	}
}
