import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// A test instance (`NodeInfo.testHostNodeID`) is listed only by instances on its own Mac: over Nearby, over iCloud and
/// from the node cache. Plain nodes are unaffected.
@MainActor struct NodeLinkTestInstanceTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()
	let cache = RemoteNodeCache(directory: FileManager.default.temporaryDirectory.appending(path: "TestInstanceCache-\(UUID().uuidString)"))
	/// The hardware-derived id of the Mac `LinkSample.local` runs on.
	static let thisMac = LinkSample.local.id

	static func testInstance(_ id: String, on host: String) -> NodeSnapshot {
		var snapshot = LinkSample.snapshot(node: id)
		snapshot.node.testHostNodeID = host
		return snapshot
	}

	private func startedLink(as node: NodeInfo = LinkSample.local) async -> (NodeLink, FakeTransport) {
		let link = NodeLink(nodeInfo: { node }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud)
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .on && link.state.isOn })
		return (link, transports.last!)
	}

	private func nearby(_ snapshots: [(String, NodeSnapshot)], on transport: FakeTransport) throws {
		for (peer, snapshot) in snapshots {
			transport.emit(.peerConnected(LinkSample.peer(peer)))
			transport.emit(.messageReceived(try LinkSample.message(snapshot), from: LinkSample.peer(peer)))
		}
	}

	@Test func overNearbyAForeignTestInstanceIsIgnoredAndNotCounted() async throws {
		let (link, transport) = await startedLink()
		try nearby([("p-foreign", Self.testInstance("foreign", on: "laptop")), ("p-same", Self.testInstance("sibling", on: Self.thisMac)), ("p-mac", LinkSample.snapshot(node: "studio"))], on: transport)
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil && link.remoteNodes["sibling"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["sibling", "studio"])
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 2) })
		await link.stop()
	}

	@Test func aTestInstanceListsItsSiblingButNotAForeignOne() async throws {
		let local = NodeInfo(id: "local-test", name: "Here", appVersion: "1.0", testHostNodeID: "mac")
		let (link, transport) = await startedLink(as: local)
		try nearby([("p-foreign", Self.testInstance("foreign", on: "laptop")), ("p-same", Self.testInstance("sibling", on: "mac")), ("p-mac", LinkSample.snapshot(node: "mac"))], on: transport)
		#expect(await LinkSample.eventually { link.remoteNodes["mac"] != nil && link.remoteNodes["sibling"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["mac", "sibling"])
		await link.stop()
	}

	@Test func overICloudAForeignTestInstanceIsIgnored() async throws {
		let (link, _) = await startedLink()
		cloud.emit(.received(try [Self.testInstance("foreign", on: "laptop"), Self.testInstance("unknown", on: ""), Self.testInstance("sibling", on: Self.thisMac), LinkSample.snapshot(node: "studio")].map { try FakeCloud.record($0) }))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil && link.remoteNodes["sibling"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["sibling", "studio"])
		#expect(link.cloudNodes["foreign"] == nil && link.cloudNodes["unknown"] == nil)
		await link.stop()
	}

	@Test func aCachedForeignTestInstanceIsDropped() async throws {
		let nodes = [Self.testInstance("foreign", on: "laptop"), Self.testInstance("sibling", on: Self.thisMac), LinkSample.snapshot(node: "studio")]
		try cache.save(nodes.map { RemoteNode(snapshot: $0, receivedAt: .now, source: .cloud, isConnected: false) })
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: ScriptedKeys(cached: nil, current: nil), makeTransport: transports.make, nodeCache: cache)
		link.start()
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["sibling", "studio"])
		await link.stop()
	}
}
