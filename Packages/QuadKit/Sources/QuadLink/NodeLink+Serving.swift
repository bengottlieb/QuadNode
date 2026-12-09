import Foundation
import Nearby
import QuadModels

/// Serving follows as a session's owner (docs/protocol.md §6): a follow marker for a session this node publishes starts
/// a feed (`NodeLink+Feed.swift`) from the follower's cursor, kept alive by later markers for `lifetime` after their
/// timestamp; a stop marker or expiry ends it. Each follower of a session has its own feed. A session this node
/// doesn't publish, or has no transcript for, is answered with `TranscriptUnavailable`. Every change to the served
/// follows updates the live state followers get (`NodeLink+LiveState.swift`). A follow is served over the route its
/// marker came by; a marker by the other route restarts it there from its cursor (iCloud: `NodeLink+CloudServing.swift`).
extension NodeLink {
	func receive(_ follow: TranscriptFollow, via origin: NodeOrigin) {
		guard let node, follow.ownerNodeID == node.id, follow.followerNodeID != node.id, !ignoredNodeIDs.contains(follow.followerNodeID) else { return }
		if case .nearby(let peer) = origin, nodeByPeer.updateValue(follow.followerNodeID, forKey: peer.id) != follow.followerNodeID { updateFollowRoutes() }
		defer { servedFollowsChanged() }
		let key = ServedFollow.Key(follower: follow.followerNodeID, session: follow.sessionID)
		guard !follow.isStopped else {
			endServing(key)
			return
		}
		guard let url = transcriptLocator?(follow.sessionID) else {
			endServing(key)
			refuse(follow.sessionID, to: follow.followerNodeID, throughICloud: origin.isCloud)
			return
		}
		let lifetime = origin.isCloud ? followSettings.cloudLifetime : followSettings.lifetime
		let expiresAt = min(follow.sentAt, .now).addingTimeInterval(lifetime)
		let previous = servedFollows[key]
		if var served = previous, served.isCloud == origin.isCloud, !served.needsRestart(at: follow.cursor) {
			served.expiresAt = max(served.expiresAt, expiresAt)
			served.acknowledged = follow.cursor
			servedFollows[key] = served
			if served.isCloud { deleteAcknowledgedChunks(key) }
			return
		}
		endServing(key)
		// A feed on another route, or one through iCloud (whose live state record just went), sends it again.
		if let previous, previous.isCloud || origin.isCloud { control.liveStatesSent[key] = nil }
		if origin.isCloud { cloudDelete([NodeCloudMessage.name(.unavailable, from: node.id, to: key.follower, session: key.session)]) }
		servedGeneration += 1
		var served = ServedFollow(generation: servedGeneration, isCloud: origin.isCloud, expiresAt: expiresAt, acknowledged: follow.cursor)
		#if os(macOS)
			served.feed = startFeed(key, url: url, cursor: follow.cursor, generation: servedGeneration, backfillBytes: origin.isCloud ? followSettings.cloudBackfillBytes : followSettings.backfillBytes)
		#else
			_ = url
		#endif
		servedFollows[key] = served
	}

	/// Whether the feed of this generation should go on; an expired follow is dropped here.
	func isServing(_ key: ServedFollow.Key, generation: Int) -> Bool {
		guard let served = servedFollows[key], served.generation == generation else { return false }
		guard served.expiresAt > .now else {
			endServing(key)
			servedFollowsChanged()
			return false
		}
		return true
	}

	/// Sends one chunk of the feed; false (the feed stops) when it's no longer current or the follower can't be reached.
	/// What was sent is recorded before the send, so an ack that comes back at once isn't taken for a lost chunk.
	func deliver(_ chunk: TranscriptChunk, to key: ServedFollow.Key, generation: Int) async -> Bool {
		guard servedFollows[key]?.generation == generation, let data = try? chunk.encoded() else { return false }
		servedFollows[key]?.sentThrough = chunk.endLine
		if servedFollows[key]?.firstLine == nil { servedFollows[key]?.firstLine = chunk.firstLine }
		if servedFollows[key]?.isCloud == true { return cloudDeliver(chunk, encoded: data, to: key) }
		return await send(TranscriptChunkMessage(chunk: data), to: key.follower)
	}

	/// A feed ended by itself (couldn't send, or couldn't open the transcript: then the follower is told).
	func feedEnded(_ key: ServedFollow.Key, generation: Int, refusing: Bool = false) {
		guard let served = servedFollows[key], served.generation == generation else { return }
		endServing(key)
		servedFollowsChanged()
		if refusing { refuse(key.session, to: key.follower, throughICloud: served.isCloud) }
	}

	/// Ends the follow; one served through iCloud loses every record it wrote there.
	func endServing(_ key: ServedFollow.Key) {
		guard let served = servedFollows.removeValue(forKey: key) else { return }
		served.feed?.cancel()
		if served.isCloud { deleteCloudFeed(served, for: key) }
	}

	/// Ends every follow this node serves over the local network (the transport closed), or through iCloud (it stopped).
	func stopServing(throughICloud: Bool = false) {
		for (key, served) in servedFollows where served.isCloud == throughICloud { endServing(key) }
		servedFollowsChanged()
	}

	private func refuse(_ sessionID: String, to follower: String, throughICloud: Bool) {
		guard let node, let data = try? TranscriptUnavailable(ownerNodeID: node.id, sessionID: sessionID).encoded() else { return }
		guard !throughICloud else {
			cloudSave(NodeCloudMessage(kind: .unavailable, name: NodeCloudMessage.name(.unavailable, from: node.id, to: follower, session: sessionID), senderNodeID: node.id, recipientNodeID: follower, sessionID: sessionID, payload: data))
			return
		}
		Task { await send(TranscriptUnavailableMessage(unavailable: data), to: follower) }
	}
}
