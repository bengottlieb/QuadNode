import Foundation
import QuadLink
import QuadModels
import QuadSessions

/// What a session moved away from this node means for its listing (docs/protocol.md §9): given up here
/// (committed or moved), it can't be continued, taken over or deleted here; once moved it's no longer published; and
/// where the Mac it moved to lists it, that Mac's row replaces the local one (the local-hides-remote rule reversed).
extension Workspace {
	/// The session's moved mark when this node gave it up (committed or moved).
	public func givenUp(_ session: SessionSummary) -> MovedAway? {
		guard !session.isRemote, let away = movedAway[session.id], away.isGivenUp else { return nil }
		return away
	}

	/// The sessions this node publishes: the listed ones except those moved away.
	var publishableSessions: [SessionSummary] {
		movedAway.isEmpty ? sessions : sessions.filter { movedAway[$0.id]?.state != .moved }
	}

	/// Leaves out another node's copy of a session this Mac also has (the local row is the truth), except for a session
	/// this node gave up: then the copy of the Mac it moved to is the truth, and the local row goes while that Mac lists it.
	func withoutRemoteCopiesOfLocalSessions(_ sessions: [SessionSummary]) -> [SessionSummary] {
		let listedRemotely = Set(sessions.lazy.compactMap { $0.remote.map { "\($0.node.id) \($0.session.id)" } })
		let replaced = Set(sessions.lazy.filter { session in
			guard !session.isRemote, let away = self.movedAway[session.id], away.isGivenUp else { return false }
			return listedRemotely.contains("\(away.nodeID) \(session.rawID)")
		}.map(\.rawID))
		let local = Set(sessions.lazy.filter { !$0.isRemote }.map(\.rawID)).subtracting(replaced)
		return sessions.filter { $0.isRemote ? !local.contains($0.rawID) : !replaced.contains($0.rawID) }
	}

	/// Sets the session's moved state, re-listing when whether it's given up changed.
	func setMovedAway(_ away: MovedAway?, for id: String) {
		let old = movedAway[id]
		guard old != away else { return }
		movedAway[id] = away
		if old?.isGivenUp != away?.isGivenUp { updateVisibleSessions() }
	}
}
