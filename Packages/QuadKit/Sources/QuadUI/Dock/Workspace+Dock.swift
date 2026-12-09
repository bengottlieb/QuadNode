import Foundation
import QuadSessions
import SharedSettings

extension Workspace {
	/// The Dock tile's state from the statuses of all this Mac's sessions (QuadNode's hosted sessions and other apps' live
	/// sessions), plus hosted sessions whose session isn't listed yet. With `DockShowsAllMacsSetting` on (the default),
	/// other Macs' sessions animate the tile while they work (only while their Mac is connected: a remote status is
	/// `.inactive` otherwise); off, other Macs don't count at all. The needs-you badge counts only this Mac's either way.
	/// Reads the setting through `ObservedSettings`, so `Observations` (the Dock tile) sees it change.
	public var dockConstellation: DockConstellation {
		dockConstellation(includingOtherMacs: ObservedSettings.instance[DockShowsAllMacsSetting.self] ?? DockShowsAllMacsSetting.defaultValue)
	}

	func dockConstellation(includingOtherMacs: Bool) -> DockConstellation {
		let local = sessions.filter { !$0.isRemote }
		let listed = Set(local.map(\.id))
		let unlisted = hostedSessions.filter { hosted in hosted.sessionId.map { !listed.contains($0) } ?? true }
		let remoteWorking = includingOtherMacs ? sessions.filter(\.isRemote).map { status(for: $0).phase }.filter(\.isWorking) : []
		return DockConstellation(phases: local.map { status(for: $0).phase } + unlisted.map { status(for: $0).phase } + remoteWorking)
	}
}
