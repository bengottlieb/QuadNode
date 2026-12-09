import Foundation
import QuadSessions

/// The data behind the sidebar tree, smart collections and status board.
extension Workspace {
	/// From the hosted session continuing the session, if any, with the phase from `status(for:)` deciding the column.
	public func activity(for session: SessionSummary) -> SessionActivity {
		var activity = hostedSession(for: session)?.activity ?? .idle
		activity.phase = status(for: session).phase
		return activity
	}

	/// The listed sessions matching `filter`, its project filter included.
	public func filtered(_ filter: SessionFilter, now: Date = .now) -> [SessionSummary] {
		let candidates = filter.projectIDs.map { ids in sessions.filter { ids.contains(project(for: $0).id) } } ?? sessions
		return filter.apply(to: candidates, now: now, metadata: { metadata.metadata(for: $0.id) }, activity: activity(for:), pendingChanges: pendingChanges(for:), resolution: resolution(for:))
	}

	/// Project → branch → session tree of the sessions matching `filter`, with pinned ones listed on top.
	public func sessionTree(_ filter: SessionFilter = SessionFilter(), order: SessionSortOrder = .recent, now: Date = .now) -> SessionTree {
		SessionTree(sessions: filtered(filter, now: now), project: project(for:), isPinned: { metadata.metadata(for: $0.id).isPinned }, order: order)
	}

	public func board(now: Date = .now) -> SessionBoard {
		SessionBoard(sessions: sessions, now: now, metadata: { metadata.metadata(for: $0.id) }, activity: activity(for:), isScratch: { project(for: $0).kind == .scratch }, isUnresolved: { resolution(for: $0).isUnresolved })
	}

	/// Hides the session in QuadNode or shows it again. Takes effect at once: the listed copy's flag and the live
	/// statuses that read it are updated now, not at the next refresh.
	public func toggleHidden(_ session: SessionSummary) {
		metadata.toggleHidden(session.id)
		updateVisibleSessions()
		Task { await refreshStatuses() }
	}
}
