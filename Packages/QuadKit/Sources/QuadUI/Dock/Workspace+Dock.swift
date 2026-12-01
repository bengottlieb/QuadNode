import Foundation
import QuadSessions

extension Workspace {
	/// The Dock tile's state from the statuses of all sessions (QuadNode's hosted sessions and other apps' live sessions),
	/// plus hosted sessions whose session isn't listed yet.
	public var dockConstellation: DockConstellation {
		let listed = Set(sessions.map(\.id))
		let unlisted = hostedSessions.filter { hosted in hosted.sessionId.map { !listed.contains($0) } ?? true }
		return DockConstellation(phases: sessions.map { status(for: $0).phase } + unlisted.map { status(for: $0).phase })
	}
}
