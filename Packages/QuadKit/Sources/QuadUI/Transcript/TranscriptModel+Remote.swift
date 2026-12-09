import Foundation
import Observation
import QuadLink
import QuadModels
import QuadSessions

/// A session on another node: followed through `nodeLink` while it's loaded (only then does its transcript transfer),
/// shown from this node's mirror and rebuilt as lines arrive, like a tailed local transcript.
extension TranscriptModel {
	/// Where a remote session's transcript stands, for the screen.
	public enum RemoteDisplay: Hashable {
		/// Asking its Mac; `hasCopy` when a saved copy shows meanwhile.
		case loading(hasCopy: Bool)
		case live
		/// Its Mac can't be reached: the saved copy, current as of `updatedAt` (nil when unknown), or none.
		case savedCopy(updatedAt: Date?)
		case noCopy
		/// Its Mac won't share this session's transcript.
		case unavailable(hasCopy: Bool)
	}

	public var remoteDisplay: RemoteDisplay {
		let hasCopy = followState?.mirror != nil || hasRemoteHistory
		switch followState?.status {
		case .live: return .live
		case .connecting: return .loading(hasCopy: hasCopy)
		case .unavailable: return .unavailable(hasCopy: hasCopy)
		case .unreachable, nil: return hasCopy ? .savedCopy(updatedAt: followState?.mirror?.updatedAt) : .noCopy
		}
	}

	/// Follows the session until the calling task is cancelled, then stops following.
	func followRemote() async throws {
		guard let remote = session.remote, let nodeLink, let mirror = nodeLink.mirror else { throw SessionStoreError.notImplemented }
		let key = TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
		let isCodex = remote.agent == .codex
		nodeLink.startFollowing(key)
		defer { nodeLink.stopFollowing(key) }
		var offset = 0
		var omitsEarlier = false
		var showsEntries = false
		for await followed in Observations({ @MainActor in nodeLink.followedTranscripts[key] }) {
			try Task.checkCancellation()
			let start = offset
			// Read and decoded off the main actor: a first backfill is megabytes of JSON.
			let read = await BlockingIO.run {
				let read = mirror.lines(of: key, from: start)
				// A Codex session's lines are kept raw: a later line can replace an earlier one (`CodexTranscriptLine`).
				let entries = isCodex ? [] : read.lines.compactMap { try? JSONLines.decode(TranscriptEntry.self, from: $0) }
				return (entries: entries, lines: isCodex ? read.lines : [], end: read.end)
			}
			offset = read.end
			let added = isCodex ? addCodexLines(read.lines) : add(read.entries)
			let omits = (followed?.mirror?.firstLine ?? 0) > 0
			// Until the first entries are on screen, build at once and only then take the follow's new state, so the
			// banner never says live over an empty transcript while its first lines are still being folded.
			if isLoading || (added && !showsEntries) {
				fold = await rebuiltFold(omitsEarlierHistory: omits)
				followState = followed
				showsEntries = hasRemoteHistory
				omitsEarlier = omits
				isLoading = false
				continue
			}
			followState = followed
			guard added || omits != omitsEarlier else { continue }
			omitsEarlier = omits
			scheduleRebuild(omitsEarlierHistory: omits)
		}
		try Task.checkCancellation()
	}
}
