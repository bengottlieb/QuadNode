import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// `RemoteNode.lastHeardAt` takes both paths: a Nearby snapshot kept after disconnecting is refreshed by the node's
/// iCloud keep-alive, though the older cloud snapshot isn't listed; and it survives the node cache.
@MainActor struct NodeLinkHeardFromTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()

	@Test func cloudKeepAliveRefreshesAHeldNearbySnapshot() async throws {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud)
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .on && link.state.isOn })
		let transport = try #require(transports.last)
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio", sessions: ["live"], at: 30)), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == true })
		transport.emit(.peerDisconnected(LinkSample.peer("p1", state: .disconnected)))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == false })
		let heardNearby = try #require(link.remoteNodes["studio"]).lastHeardAt

		let keepAlive = heardNearby + 0.5
		try await Task.sleep(for: .seconds(0.6))
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "studio", sessions: ["cloud"], at: 10), updatedAt: keepAlive)]))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.lastHeardAt == keepAlive })
		let studio = try #require(link.remoteNodes["studio"])
		#expect(studio.source == .nearby && studio.snapshot.sessions.map(\.id) == ["live"])
		#expect(studio.isStatusCurrent(cloudFreshness: 1, now: keepAlive + 0.9))
		#expect(!studio.isStatusCurrent(cloudFreshness: 1, now: keepAlive + 1.1))
		await link.stop()
	}

	@Test func nodeCacheKeepsLastHeardAt() throws {
		let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
		defer { try? FileManager.default.removeItem(at: directory) }
		let cache = RemoteNodeCache(directory: directory)
		// Whole seconds: the cache stores dates to the second.
		let received = Date(timeIntervalSince1970: (Date.now - 600).timeIntervalSince1970.rounded())
		let node = RemoteNode(snapshot: LinkSample.snapshot(node: "studio"), receivedAt: received, source: .nearby, isConnected: false, lastHeardAt: received + 300)
		try cache.save([node])
		let loaded = try #require(cache.load().first)
		#expect(loaded.lastHeardAt == received + 300)
		#expect(loaded.receivedAt == received)
	}
}
