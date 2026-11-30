import Foundation
import QuadSessions

/// The data behind the sidebar tree, smart collections and status board.
extension Workspace {
	/// From the QuadNode chat continuing the session, if any, with the phase from `status(for:)` deciding the column.
	public func activity(for session: SessionSummary) -> SessionActivity {
		var activity = chat(for: session)?.activity ?? .idle
		activity.phase = status(for: session).phase
		return activity
	}

	public func filtered(_ filter: SessionFilter, now: Date = .now) -> [SessionSummary] {
		filter.apply(to: sessions, now: now, metadata: { metadata.metadata(for: $0.id) }, activity: activity(for:))
	}

	/// Project → branch → session tree of the sessions matching `filter`, with pinned ones listed on top.
	public func sessionTree(_ filter: SessionFilter = SessionFilter(), now: Date = .now) -> SessionTree {
		SessionTree(sessions: filtered(filter, now: now), project: projects.project(for:), isPinned: { metadata.metadata(for: $0.id).isPinned })
	}

	public func board(now: Date = .now) -> SessionBoard {
		SessionBoard(sessions: sessions, now: now, metadata: { metadata.metadata(for: $0.id) }, activity: activity(for:), isScratch: { projects.project(for: $0).kind == .scratch })
	}
}
