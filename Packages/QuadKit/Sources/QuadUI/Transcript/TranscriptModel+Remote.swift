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
		let hasCopy = followState?.mirror != nil || !entries.isEmpty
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
		nodeLink.startFollowing(key)
		defer { nodeLink.stopFollowing(key) }
		var offset = 0
		var omitsEarlier = false
		var showsEntries = false
		for await followed in Observations({ @MainActor in nodeLink.followedTranscripts[key] }) {
			try Task.checkCancellation()
			let start = offset
			let read = await BlockingIO.run { mirror.lines(of: key, from: start) }
			offset = read.end
			let added = add(read.lines.compactMap { try? JSONLines.decode(TranscriptEntry.self, from: $0) })
			let omits = (followed?.mirror?.firstLine ?? 0) > 0
			// Until the first entries are on screen, build at once and only then take the follow's new state, so the
			// banner never says live over an empty transcript while its first lines are still being folded.
			if isLoading || (added && !showsEntries) {
				fold = await TranscriptFold.build(sessionId: session.id, entries: entries, omitsEarlierHistory: omits)
				followState = followed
				showsEntries = !entries.isEmpty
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

	/// Rebuilds shortly after lines stop arriving, as `follow(_:)` does.
	private func scheduleRebuild(omitsEarlierHistory: Bool) {
		rebuildTask?.cancel()
		rebuildTask = Task {
			try await Task.sleep(for: .milliseconds(250))
			fold = await TranscriptFold.build(sessionId: session.id, entries: entries, omitsEarlierHistory: omitsEarlierHistory)
		}
	}
}
