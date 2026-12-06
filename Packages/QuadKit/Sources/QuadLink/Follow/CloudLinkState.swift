import Foundation
import QuadModels

/// `NodeLink`'s bookkeeping for following and control through iCloud (docs/protocol.md §8; `NodeLink.cloudLink`).
struct CloudLinkState {
	/// The node-to-node records this node has written and not deleted, by name: anything of its own it fetches that
	/// isn't here is a leftover and gets deleted.
	var own: [String: NodeCloudMessage] = [:]
	/// Saves and deletes go to the transport one at a time, in order; sends at most every `cloudSendInterval`.
	var operations: Task<Void, Never>?
	var pendingSend: Task<Void, Never>?
	var lastSend: ContinuousClock.Instant?
	/// Fetches the requests zone on a schedule (and the transfer zone's fallback), sweeps, and keeps routes current.
	var loop: Task<Void, Never>?
	var lastRequestFetch: ContinuousClock.Instant?

	/// Follower: the one transfer fetch running, whether another was asked for meanwhile, and when the last one began.
	var transferFetch: Task<Void, Never>?
	var transferFetchAgain = false
	var lastTransferFetch: ContinuousClock.Instant?
	/// Follower: when the last feed head seen per followed session was written, chunks that arrived before the lines
	/// they follow, the time of the live state applied, and the last marker written (cursor, when).
	var feedHeads: [TranscriptFollowKey: Date] = [:]
	var heldChunks: [TranscriptFollowKey: [Int: TranscriptChunk]] = [:]
	var liveStateTimes: [TranscriptFollowKey: Date] = [:]
	var markers: [TranscriptFollowKey: (cursor: Int?, at: ContinuousClock.Instant)] = [:]

	/// Forgets a follow this node stopped following.
	mutating func forget(_ key: TranscriptFollowKey) {
		feedHeads[key] = nil
		heldChunks[key] = nil
		liveStateTimes[key] = nil
		markers[key] = nil
	}
}
