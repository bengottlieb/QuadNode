import Foundation
import QuadModels

/// A node not connected over Nearby keeps its status only while it was heard from recently (`RemoteNode.lastHeardAt`),
/// and nothing arrives to say it went silent, so the listing is rebuilt when each freshness deadline passes: a Mac that
/// went silent stops showing as running.
extension Workspace {
	/// Until cancelled (by the next change of `nodes`): at each node's status expiry, lists `nodes` again.
	func expireRemoteStatuses(of nodes: [RemoteNode]) async {
		let freshness = nodeLink?.cloudFreshness
		while let deadline = nodes.compactMap({ $0.statusExpiry(cloudFreshness: freshness) }).min() {
			// Just past the deadline, since a snapshot exactly at its limit still counts as fresh.
			try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow) + 0.05))
			guard !Task.isCancelled else { return }
			replaceRemoteSessions(from: nodes)
		}
	}
}
