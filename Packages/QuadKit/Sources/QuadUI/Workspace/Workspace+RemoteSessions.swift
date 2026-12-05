import Foundation
import Observation
import QuadLink
import QuadModels
import QuadSessions

/// The sessions on the user's other Macs, listed read-only next to this Mac's (`SessionSummary.remote`), from the
/// snapshots `nodeLink` received. Nothing is listed while sharing is off.
extension Workspace {
	/// Follows the link's remote nodes (snapshots, connections) and its on/off state until the calling task is cancelled.
	public func watchRemoteNodes() async {
		guard let nodeLink else { return }
		for await nodes in Observations({ @MainActor in nodeLink.state == .off ? [] : Array(nodeLink.remoteNodes.values) }) {
			replaceRemoteSessions(from: nodes)
		}
	}

	/// Replaces the listed remote sessions with those of `nodes` (`RemoteSession.summaries(from:now:)`), as
	/// `refresh()` replaces this node's own.
	func replaceRemoteSessions(from nodes: [RemoteNode], now: Date = .now) {
		let remote = RemoteSession.summaries(from: nodes, now: now)
		guard !remote.isEmpty || allSessions.contains(where: \.isRemote) else { return }
		replaceSessions(from: .remote, with: remote)
	}

	/// Leaves out another node's copy of a session this Mac also has (a second instance on this Mac publishes the same
	/// `~/.claude`): the transcript is on this disk, so the local row is the truth. `updateVisibleSessions()` applies it,
	/// so local sessions appearing later drop their copies too.
	func withoutRemoteCopiesOfLocalSessions(_ sessions: [SessionSummary]) -> [SessionSummary] {
		let local = Set(sessions.lazy.filter { !$0.isRemote }.map(\.rawID))
		return sessions.filter { !$0.isRemote || !local.contains($0.rawID) }
	}

	/// Rebuilds `localProjectsByIdentity` from the listed local sessions' projects (two checkouts of one repository: the
	/// first id alphabetically). Runs when the listing, a resolved project or a resolved identity changes; does nothing
	/// while no remote session is listed, so no identity is resolved for this alone.
	func updateLocalProjectIdentities() {
		guard sessions.contains(where: \.isRemote) else {
			if !localProjectsByIdentity.isEmpty { localProjectsByIdentity = [:] }
			return
		}
		var byIdentity: [String: ProjectKey] = [:]
		for key in Set(sessions.lazy.filter { !$0.isRemote }.map(project(for:))) {
			let id = projectIdentity(for: key).id
			if byIdentity[id].map({ $0.id > key.id }) ?? true { byIdentity[id] = key }
		}
		if byIdentity != localProjectsByIdentity { localProjectsByIdentity = byIdentity }
	}
}
