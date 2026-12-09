import Foundation
import QuadModels
import QuadSessions

/// The sidebar's node filter (`SessionFilter.nodeID`): only one other Mac's sessions. In memory only, unlike the
/// collection and tags (`SidebarFilterStorage`).
extension Workspace {
	/// Filters the list to the sessions on `nodeID`, or removes that filter when it's already on.
	public func toggleNodeFilter(_ nodeID: String) {
		filter.nodeID = filter.nodeID == nodeID ? nil : nodeID
	}

	/// The node with `id`, from a listed session of its or the link's latest snapshot; nil once neither knows it.
	func knownNode(id: String) -> NodeInfo? {
		sessions.lazy.compactMap(\.remote?.node).first { $0.id == id } ?? nodeLink?.remoteNodes[id]?.snapshot.node
	}
}
