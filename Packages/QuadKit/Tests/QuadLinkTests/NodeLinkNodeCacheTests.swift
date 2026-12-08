import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// A cold launch lists the other nodes' sessions from the last run at once (the iOS client and the Mac both wait
/// seconds for Nearby or iCloud otherwise), but never lets that copy beat what's heard live.
@MainActor struct NodeLinkNodeCacheTests {
	let transports = FakeTransports()
	let cache = RemoteNodeCache(directory: FileManager.default.temporaryDirectory.appending(path: "NodeCache-\(UUID().uuidString)"))

	private func cached(_ node: String, sessions: [String], at seconds: TimeInterval, receivedAt: Date = .now) -> RemoteNode {
		RemoteNode(snapshot: LinkSample.snapshot(node: node, sessions: sessions, at: seconds), receivedAt: receivedAt, source: .cloud, isConnected: true)
	}

	/// The account never answers and nothing connects: the cached node is still listed, as not connected.
	@Test func listsCachedNodesBeforeAnythingConnects() async throws {
		try cache.save([cached("studio", sessions: ["a"], at: 10)])
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: ScriptedKeys(cached: nil, current: nil), makeTransport: transports.make, nodeCache: cache)
		link.start()
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil })
		#expect(link.remoteNodes["studio"]?.isConnected == false)
		#expect(link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["a"])
		await link.stop()
	}

	/// A newer snapshot heard live replaces the cached one, and is what the next launch starts from.
	@Test func liveSnapshotReplacesTheCachedOneAndIsSaved() async throws {
		try cache.save([cached("studio", sessions: ["old"], at: 10)])
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, nodeCache: cache)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn && link.remoteNodes["studio"] != nil })
		let transport = try #require(transports.last)
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio", sessions: ["new"], at: 20)), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["new"] })
		var saved: [RemoteNode] = []
		for _ in 0..<50 where saved.first?.snapshot.sessions.map(\.id) != ["new"] {
			try await Task.sleep(for: .milliseconds(100))
			saved = cache.load()
		}
		#expect(saved.map(\.snapshot.sessions).first?.map(\.id) == ["new"])
		#expect(saved.allSatisfy { !$0.isConnected })
		await link.stop()
	}

	/// A node not heard from for a day isn't listed anywhere (`RemoteNode.retention`), cached or not.
	@Test func dropsNodesPastRetention() throws {
		let now = Date.now
		try cache.save([cached("fresh", sessions: ["a"], at: 0, receivedAt: now), cached("stale", sessions: ["b"], at: 0, receivedAt: now - RemoteNode.retention - 60)])
		#expect(cache.load(now: now).map(\.id) == ["fresh"])
	}
}
