import Foundation
import QuadModels

/// Test instances (`NodeInfo.testHostNodeID`) are listed only by instances on their own Mac. One from another Mac is
/// ignored on every path (Nearby, iCloud, the node cache) like a snapshot of too old a version, and is remembered, so it
/// can't follow, control or move sessions here either.
extension NodeLink {
	/// Whether this node keeps another node's snapshot: an accepted version (`NodeSnapshot.isAccepted`) from a node this
	/// one accepts (`NodeInfo.accepts(_:)`). A test instance is refused while this node isn't known yet.
	func accepts(_ snapshot: NodeSnapshot) -> Bool {
		guard snapshot.isAccepted else { return false }
		guard snapshot.node.isTestInstance else { return true }
		if let node, node.accepts(snapshot.node) { return true }
		ignoredNodeIDs.insert(snapshot.node.id)
		return false
	}
}
