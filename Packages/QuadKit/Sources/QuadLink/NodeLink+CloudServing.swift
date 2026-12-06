import Foundation
import QuadModels

/// Serving a follow through iCloud, as the session's owner (docs/protocol.md §8). The feed reads new lines every
/// `cloudPoll`, so lines are batched into few records; each chunk becomes a write-once record in the transfer zone and
/// the feed head (a request record) is rewritten so the follower knows to fetch. Chunks the marker acknowledges are
/// deleted; ending the follow deletes everything it wrote. The live state goes the same way, one record at a time.
extension NodeLink {
	/// How often the follow's feed looks for new lines.
	func feedPoll(_ key: ServedFollow.Key) -> Duration {
		servedFollows[key]?.isCloud == true ? followSettings.cloudPoll : followSettings.poll
	}

	/// Writes the chunk to the transfer zone and moves the feed head; false (the feed stops) when iCloud is off.
	func cloudDeliver(_ chunk: TranscriptChunk, encoded data: Data, to key: ServedFollow.Key) -> Bool {
		guard let node else { return false }
		let name = NodeCloudMessage.uniqueName(.chunk)
		guard cloudSave(NodeCloudMessage(kind: .chunk, name: name, senderNodeID: node.id, recipientNodeID: key.follower, sessionID: key.session, payload: data)) else { return false }
		servedFollows[key]?.cloudChunks[name] = chunk.startLine..<chunk.endLine
		writeFeedHead(key)
		return true
	}

	/// Replaces the follow's live state record with `data` and moves the feed head.
	func cloudDeliverLiveState(_ data: Data, to key: ServedFollow.Key) {
		guard let node else { return }
		let name = NodeCloudMessage.uniqueName(.liveState)
		guard cloudSave(NodeCloudMessage(kind: .liveState, name: name, senderNodeID: node.id, recipientNodeID: key.follower, sessionID: key.session, payload: data)) else { return }
		if let previous = servedFollows[key]?.liveStateName { cloudDelete([previous]) }
		servedFollows[key]?.liveStateName = name
		writeFeedHead(key)
	}

	private func writeFeedHead(_ key: ServedFollow.Key) {
		guard let node, let served = servedFollows[key] else { return }
		guard let data = try? TranscriptFeedHead(ownerNodeID: node.id, followerNodeID: key.follower, sessionID: key.session, endLine: served.sentThrough).encoded() else { return }
		let name = NodeCloudMessage.name(.feedHead, from: node.id, to: key.follower, session: key.session)
		cloudSave(NodeCloudMessage(kind: .feedHead, name: name, senderNodeID: node.id, recipientNodeID: key.follower, sessionID: key.session, payload: data))
	}

	/// Deletes the chunk records wholly before the follower's cursor.
	func deleteAcknowledgedChunks(_ key: ServedFollow.Key) {
		guard let served = servedFollows[key], let cursor = served.acknowledged else { return }
		let done = served.cloudChunks.filter { $0.value.upperBound <= cursor }.map(\.key)
		guard !done.isEmpty else { return }
		for name in done { servedFollows[key]?.cloudChunks[name] = nil }
		cloudDelete(done)
	}

	/// Everything an ended follow wrote: its chunks, its live state and its feed head.
	func deleteCloudFeed(_ served: ServedFollow, for key: ServedFollow.Key) {
		guard let node else { return }
		var names = Array(served.cloudChunks.keys) + [NodeCloudMessage.name(.feedHead, from: node.id, to: key.follower, session: key.session)]
		if let live = served.liveStateName { names.append(live) }
		cloudDelete(names)
	}
}
