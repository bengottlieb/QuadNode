import Foundation
import QuadModels

/// Following another node's session transcript (docs/protocol.md §6): while a view has the session open, the follow
/// marker goes to the owner by its route (when it can be reached) with the mirror's cursor, again every `heartbeat` and
/// after every chunk that adds lines (the ack); chunks are appended to the mirror when they continue it, and a gap
/// re-sends the real cursor. Leaving sends a stop marker. Nothing transfers for a session nobody has open. Through
/// iCloud the marker is a record (`NodeLink+CloudFollowing.swift`), deleted on leaving or on moving to Nearby.
extension NodeLink {
	/// Starts following the session, or counts one more view of a session already followed; balance with `stopFollowing`.
	/// Does nothing without a mirror.
	public func startFollowing(_ key: TranscriptFollowKey) {
		guard mirror != nil else { return }
		followCounts[key, default: 0] += 1
		guard followCounts[key] == 1 else { return }
		let route = route(to: key.nodeID)
		followedTranscripts[key] = FollowedTranscript(status: canReach(key.nodeID) ? .connecting : .unreachable)
		followedTranscripts[key]?.isThroughICloud = route.isCloud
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
		endFollowing(key)
	}

	/// Stops following the session however many views have it open (they stop following it as they go), and tells the owner.
	func endFollowing(_ key: TranscriptFollowKey) {
		sendFollow(key, isStopped: true)
		followCounts[key] = nil
		followedTranscripts[key] = nil
		cloudLink.forget(key)
		clearControl(key, forgettingCommands: true)
		if followCounts.isEmpty {
			followHeartbeat?.cancel()
			followHeartbeat = nil
		}
	}

	/// Sends the follow marker with the mirror's cursor by the owner's route, or marks the follow unreachable. A marker
	/// record left in iCloud goes once the follow ends or no longer goes through iCloud.
	func sendFollow(_ key: TranscriptFollowKey, isStopped: Bool = false) {
		guard let node else { return }
		let route = route(to: key.nodeID)
		if isStopped || !route.isCloud { deleteCloudFollow(key) }
		if case .unreachable = route {
			if followedTranscripts[key] != nil { followedTranscripts[key]?.status = .unreachable }
			if followedTranscripts[key]?.isThroughICloud == true { followedTranscripts[key]?.isThroughICloud = false }
			return
		}
		if followedTranscripts[key]?.status == .unreachable { followedTranscripts[key]?.status = .connecting }
		if followedTranscripts[key] != nil, followedTranscripts[key]?.isThroughICloud != route.isCloud { followedTranscripts[key]?.isThroughICloud = route.isCloud }
		let follow = TranscriptFollow(followerNodeID: node.id, ownerNodeID: key.nodeID, sessionID: key.sessionID, cursor: followedTranscripts[key]?.mirror?.nextLine, isStopped: isStopped, formats: TranscriptFollow.readableFormats)
		if route.isCloud {
			if !isStopped { sendCloudFollow(follow) }
			return
		}
		guard let data = try? follow.encoded() else { return }
		Task { await send(TranscriptFollowMessage(follow: data), to: key.nodeID) }
	}

	/// Appends the chunk when it continues the mirror. With `holdingGaps` (chunks from iCloud, which come in any order)
	/// one that starts past the mirror is kept until the lines before it arrive.
	func receive(_ chunk: TranscriptChunk, holdingGaps: Bool = false) {
		let key = TranscriptFollowKey(nodeID: chunk.ownerNodeID, sessionID: chunk.sessionID)
		guard followedTranscripts[key] != nil else { return }
		withMirror { $0.append(chunk, to: key) } then: { [weak self] result in
			self?.apply(result, for: key)
			if holdingGaps { self?.applied(cloudChunk: chunk, result: result, for: key) }
		}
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
