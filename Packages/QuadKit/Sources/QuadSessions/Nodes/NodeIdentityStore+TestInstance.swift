import Foundation

extension NodeIdentityStore {
	/// A test instance's store (the app's `QUADNODE_NODE_DIRECTORY`, DEBUG builds only): mints its id into `directory`
	/// like `init(directory:)`, and stamps its node with this Mac's derived id as `NodeInfo.testHostNodeID`, so only
	/// instances on this Mac list it. When the hardware identifier can't be read the host id is "", which no instance
	/// accepts.
	public static func testInstance(directory: URL) -> NodeIdentityStore {
		NodeIdentityStore(directory: directory, hardware: nil, testHost: { Hardware.current()?.nodeID ?? "" })
	}
}
