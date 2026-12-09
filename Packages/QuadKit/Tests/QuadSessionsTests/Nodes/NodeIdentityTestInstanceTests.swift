import Foundation
import Testing
@testable import QuadSessions

/// Only a test instance's store (`testInstance(directory:)`) marks its node with the host Mac's id; the app's store and
/// plain minting stores publish plain nodes.
struct NodeIdentityTestInstanceTests {
	let directory = FileManager.default.temporaryDirectory.appending(path: "NodeIdentityTestInstanceTests-\(UUID().uuidString)/QuadNode")
	let hardware = NodeIdentityStore.Hardware(identifier: "C02XG0FDH7JY", userID: 501)

	@Test func aTestInstanceMintsItsIDAndStampsThisMacs() {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let info = NodeIdentityStore.testInstance(directory: directory).nodeInfo(appVersion: "1")
		#expect(info.testHostNodeID == (NodeIdentityStore.Hardware.current()?.nodeID ?? ""))
		#expect(UUID(uuidString: info.id) != nil && info.id != info.testHostNodeID)
		#expect(NodeIdentityStore.testInstance(directory: directory).id() == info.id)
		#expect(NodeIdentityStore.testInstance(directory: directory).previousID() == nil)
	}

	@Test func anUnreadableHostIsStampedEmpty() {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let store = NodeIdentityStore(directory: directory, hardware: nil, testHost: { "" })
		#expect(store.nodeInfo(appVersion: "1").testHostNodeID == "")
	}

	@Test func theAppsStoreAndPlainStoresAreNotTestInstances() {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let derived = NodeIdentityStore(directory: directory, hardware: { hardware }).nodeInfo(appVersion: "1")
		#expect(derived.id == hardware.nodeID && derived.testHostNodeID == nil)
		#expect(NodeIdentityStore(directory: directory).nodeInfo(appVersion: "1").testHostNodeID == nil)
	}
}
