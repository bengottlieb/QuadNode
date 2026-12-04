import Foundation
import QuadSessions

extension Workspace {
	/// The Dock tile's state from the statuses of all this Mac's sessions (QuadNode's hosted sessions and other apps' live
	/// sessions; not other Macs'), plus hosted sessions whose session isn't listed yet.
	public var dockConstellation: DockConstellation {
		let local = sessions.filter { !$0.isRemote }
		let listed = Set(local.map(\.id))
		let unlisted = hostedSessions.filter { hosted in hosted.sessionId.map { !listed.contains($0) } ?? true }
		return DockConstellation(phases: local.map { status(for: $0).phase } + unlisted.map { status(for: $0).phase })
	}
}
