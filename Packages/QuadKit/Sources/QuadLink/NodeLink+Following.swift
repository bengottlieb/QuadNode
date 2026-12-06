import Foundation
import QuadModels

/// Following another node's session transcript (docs/protocol.md §6): while a view has the session open, the follow
/// marker goes to the owner (when it can be reached) with the mirror's cursor, again every `heartbeat` and after every
/// chunk that adds lines (the ack); chunks are appended to the mirror when they continue it, and a gap re-sends the
/// real cursor. Leaving sends a stop marker. Nothing transfers for a session nobody has open.
extension NodeLink {
	/// Starts following the session, or counts one more view of a session already followed; balance with `stopFollowing`.
	/// Does nothing without a mirror.
	public func startFollowing(_ key: TranscriptFollowKey) {
		guard mirror != nil else { return }
		followCounts[key, default: 0] += 1
		guard followCounts[key] == 1 else { return }
		followedTranscripts[key] = FollowedTranscript(status: canReach(key.nodeID) ? .connecting : .unreachable)
		withMirror { $0.state(of: key) } then: { [weak self] state in
			guard let self, followedTranscripts[key] != nil else { return }
			followedTranscripts[key]?.mirror = state
			sendFollow(key)
		}
		startFollowHeartbeat()
	}

	/// One view fewer of the session; the last one stops following and tells the owner.
	public func stopFollowing(_ key: TranscriptFollowKey) {
		guard let count = followCounts[key] else { return }
		guard count <= 1 else { followCounts[key] = count - 1; return }
		sendFollow(key, isStopped: true)
		followCounts[key] = nil
		followedTranscripts[key] = nil
		clearControl(key, forgettingCommands: true)
		if followCounts.isEmpty {
			followHeartbeat?.cancel()
			followHeartbeat = nil
		}
	}

	/// Sends the follow marker with the mirror's cursor, or marks the follow unreachable.
	func sendFollow(_ key: TranscriptFollowKey, isStopped: Bool = false) {
		guard let node, canReach(key.nodeID) else {
			if followedTranscripts[key] != nil { followedTranscripts[key]?.status = .unreachable }
			return
		}
		if followedTranscripts[key]?.status == .unreachable { followedTranscripts[key]?.status = .connecting }
		let follow = TranscriptFollow(followerNodeID: node.id, ownerNodeID: key.nodeID, sessionID: key.sessionID, cursor: followedTranscripts[key]?.mirror?.nextLine, isStopped: isStopped)
		guard let data = try? follow.encoded() else { return }
		Task { await send(TranscriptFollowMessage(follow: data), to: key.nodeID) }
	}

	/// After connections change: follows whose owner went away are unreachable (and lose their live state); those whose
	/// owner came back ask again.
	func updateFollowRoutes() {
		for (key, followed) in followedTranscripts {
			let reachable = canReach(key.nodeID)
			if !reachable { clearControl(key) }
			if !reachable, followed.status != .unreachable { followedTranscripts[key]?.status = .unreachable }
			if reachable, followed.status == .unreachable { sendFollow(key) }
		}
	}

	func receive(_ chunk: TranscriptChunk) {
		let key = TranscriptFollowKey(nodeID: chunk.ownerNodeID, sessionID: chunk.sessionID)
		guard followedTranscripts[key] != nil else { return }
		withMirror { $0.append(chunk, to: key) } then: { [weak self] result in self?.apply(result, for: key) }
	}

	func receive(_ unavailable: TranscriptUnavailable) {
		let key = TranscriptFollowKey(nodeID: unavailable.ownerNodeID, sessionID: unavailable.sessionID)
		if followedTranscripts[key] != nil { followedTranscripts[key]?.status = .unavailable }
		clearControl(key)
	}

	private func apply(_ result: TranscriptMirror.AppendResult, for key: TranscriptFollowKey) {
		guard followedTranscripts[key] != nil else { return }
		switch result {
		case .appended(let state), .unchanged(let state):
			followedTranscripts[key]?.mirror = state
			followedTranscripts[key]?.status = .live
			if case .appended = result { sendFollow(key) }
		case .gap(let state):
			followedTranscripts[key]?.mirror = state
			sendFollow(key)
		case .rejected:
			break
		}
	}

	private func startFollowHeartbeat() {
		guard followHeartbeat == nil else { return }
		let interval = followSettings.heartbeat
		followHeartbeat = Task { [weak self] in
			while !Task.isCancelled {
				do { try await Task.sleep(for: interval) } catch { return }
				guard let self else { return }
				for key in followedTranscripts.keys { sendFollow(key) }
			}
		}
	}
}
