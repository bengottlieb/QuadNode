import Foundation
import Observation
import QuadLink
import QuadSessions

/// Follow Live Sessions on the workspace's listed sessions (`LiveSessionFollow` has the rule).
extension Workspace {
	/// The session to show instead of the selection now, nil to keep it; never while the shown session's composer holds
	/// unsent text. Hidden sessions are left out.
	public func liveSessionToFollow() -> SessionSummary? {
		let current = selectedSession
		if let remote = current?.remote, unsentDrafts.contains(Self.followKey(remote)) { return nil }
		let listed = sessions.filter { !$0.isHidden }
		guard let id = LiveSessionFollow.target(current: current.map(liveCandidate), among: listed.map(liveCandidate)) else { return nil }
		return listed.first { $0.id == id }
	}

	/// Selects `liveSessionToFollow()` whenever there is one, until the calling task is cancelled.
	public func followLiveSessions() async {
		for await session in Observations({ @MainActor [weak self] in self?.liveSessionToFollow() }) {
			if let session { select(session) }
		}
	}

	/// Notes whether a remote session's composer holds unsent text.
	func noteDraft(isEmpty: Bool, for key: TranscriptFollowKey) {
		if isEmpty { unsentDrafts.remove(key) } else { unsentDrafts.insert(key) }
	}

	private func liveCandidate(_ session: SessionSummary) -> LiveSessionFollow.Candidate {
		let status = status(for: session)
		return LiveSessionFollow.Candidate(id: session.id, phase: status.phase, turnStartedAt: status.turnStartedAt)
	}

	private static func followKey(_ remote: RemoteSession) -> TranscriptFollowKey {
		TranscriptFollowKey(nodeID: remote.node.id, sessionID: remote.session.id)
	}
}
