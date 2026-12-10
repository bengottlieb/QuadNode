import Foundation
import QuadSessions

extension Workspace {
	/// The board lane the session is in, as `SessionBoard` assigns it: its column, with a would-be Paused session that's
	/// unresolved in Unresolved. Sidebar rows show its symbol, so the sidebar and the board agree.
	func sidebarLane(for session: SessionSummary, now: Date = .now) -> SessionBoardStatus {
		let lane = SessionBoardStatus(session, metadata: metadata.metadata(for: session.id), activity: activity(for: session), now: now)
		return lane == .paused && resolution(for: session).isUnresolved ? .unresolved : lane
	}
}
