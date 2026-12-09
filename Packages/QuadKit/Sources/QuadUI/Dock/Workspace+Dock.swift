import Foundation
import QuadSessions

extension Workspace {
	/// The Dock tile's state from the statuses of all this Mac's sessions (QuadNode's hosted sessions and other apps' live
	/// sessions), plus hosted sessions whose session isn't listed yet. Other Macs' sessions animate the tile while they
	/// work (only while their Mac is connected: a remote status is `.inactive` otherwise), but the needs-you badge
	/// counts only this Mac's.
	public var dockConstellation: DockConstellation {
		let local = sessions.filter { !$0.isRemote }
		let listed = Set(local.map(\.id))
		let unlisted = hostedSessions.filter { hosted in hosted.sessionId.map { !listed.contains($0) } ?? true }
		let remoteWorking = sessions.lazy.filter(\.isRemote).map { self.status(for: $0).phase }.filter(\.isWorking)
		return DockConstellation(phases: local.map { status(for: $0).phase } + unlisted.map { status(for: $0).phase } + remoteWorking)
	}
}
