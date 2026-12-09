import Foundation

/// Test instances (`testHostNodeID`): a second QuadNode on one Mac with its own node id, for checking sharing on that
/// Mac. Other Macs never list one, so it can't show up there as a second copy of the Mac.
extension NodeInfo {
	public var isTestInstance: Bool { testHostNodeID != nil }

	/// The id of the Mac this node runs on: its own id, or a test instance's `testHostNodeID`.
	public var hostNodeID: String { testHostNodeID ?? id }

	/// Whether this node lists `other`: every plain node, and a test instance only when it runs on the same Mac (a
	/// non-empty host id equal to this node's `hostNodeID`), so two test instances on one Mac still see each other.
	public func accepts(_ other: NodeInfo) -> Bool {
		guard let host = other.testHostNodeID else { return true }
		return !host.isEmpty && host == hostNodeID
	}
}
