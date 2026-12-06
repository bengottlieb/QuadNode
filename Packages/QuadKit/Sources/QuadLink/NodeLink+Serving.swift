import Foundation
import Nearby
import QuadModels

/// Serving follows as a session's owner (docs/protocol.md §6): a follow marker for a session this node publishes starts
/// a feed (`NodeLink+Feed.swift`) from the follower's cursor, kept alive by later markers for `lifetime` after their
/// timestamp; a stop marker or expiry ends it. Each follower of a session has its own feed. A session this node
/// doesn't publish, or has no transcript for, is answered with `TranscriptUnavailable`. Every change to the served
/// follows updates the live state followers get (`NodeLink+LiveState.swift`).
extension NodeLink {
	func receive(_ follow: TranscriptFollow, from peer: NearbyPeer) {
		guard let node, follow.ownerNodeID == node.id, follow.followerNodeID != node.id else { return }
		if nodeByPeer.updateValue(follow.followerNodeID, forKey: peer.id) != follow.followerNodeID { updateFollowRoutes() }
		defer { servedFollowsChanged() }
		let key = ServedFollow.Key(follower: follow.followerNodeID, session: follow.sessionID)
		guard !follow.isStopped else {
			endServing(key)
			return
		}
		guard let url = transcriptLocator?(follow.sessionID) else {
			endServing(key)
			refuse(follow.sessionID, to: follow.followerNodeID)
			return
		}
		let expiresAt = min(follow.sentAt, .now).addingTimeInterval(followSettings.lifetime)
		if var served = servedFollows[key], !served.needsRestart(at: follow.cursor) {
			served.expiresAt = max(served.expiresAt, expiresAt)
			served.acknowledged = follow.cursor
			servedFollows[key] = served
			return
		}
		endServing(key)
		servedGeneration += 1
		var served = ServedFollow(generation: servedGeneration, expiresAt: expiresAt, acknowledged: follow.cursor)
		#if os(macOS)
			served.feed = startFeed(key, url: url, cursor: follow.cursor, generation: servedGeneration)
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
		return await send(TranscriptChunkMessage(chunk: data), to: key.follower)
	}

	/// A feed ended by itself (couldn't send, or couldn't open the transcript: then the follower is told).
	func feedEnded(_ key: ServedFollow.Key, generation: Int, refusing: Bool = false) {
		guard servedFollows[key]?.generation == generation else { return }
		endServing(key)
		servedFollowsChanged()
		if refusing { refuse(key.session, to: key.follower) }
	}

	func endServing(_ key: ServedFollow.Key) {
		servedFollows.removeValue(forKey: key)?.feed?.cancel()
	}

	/// Ends every follow this node serves (the transport closed).
	func stopServing() {
		for served in servedFollows.values { served.feed?.cancel() }
		servedFollows.removeAll()
		servedFollowsChanged()
	}

	private func refuse(_ sessionID: String, to follower: String) {
		guard let node, let data = try? TranscriptUnavailable(ownerNodeID: node.id, sessionID: sessionID).encoded() else { return }
		Task { await send(TranscriptUnavailableMessage(unavailable: data), to: follower) }
	}
}
