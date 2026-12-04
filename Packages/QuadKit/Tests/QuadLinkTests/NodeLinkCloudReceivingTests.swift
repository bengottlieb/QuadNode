import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// How snapshots from iCloud merge with Nearby's in `remoteNodes`.
@MainActor struct NodeLinkCloudReceivingTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()

	private func startedLink() async -> (NodeLink, FakeTransport) {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud)
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .on && link.state.isOn })
		return (link, transports.last!)
	}

	private func nearby(_ snapshot: NodeSnapshot, on transport: FakeTransport) throws {
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		transport.emit(.messageReceived(try LinkSample.message(snapshot), from: LinkSample.peer("p1")))
	}

	@Test func cloudOnlyNodeIsListedNotConnected() async throws {
		let (link, _) = await startedLink()
		let published = Date.now.addingTimeInterval(-600)
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "studio"), updatedAt: published)]))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil })
		let studio = try #require(link.remoteNodes["studio"])
		#expect(studio.source == .cloud && !studio.isConnected)
		#expect(studio.receivedAt == published)
		await link.stop()
	}

	@Test func ignoresItsOwnRecordAndUnreadableOnes() async throws {
		let (link, _) = await startedLink()
		var foreignID = try FakeCloud.record(LinkSample.snapshot(node: LinkSample.local.id))
		foreignID.nodeID = "other-id"
		cloud.emit(.received([
			try FakeCloud.record(LinkSample.snapshot(node: LinkSample.local.id)),
			foreignID,
			NodeCloudRecord(nodeID: "broken", updatedAt: LinkSample.start, snapshot: Data("not a snapshot".utf8)),
			try FakeCloud.record(LinkSample.snapshot(node: "laptop")),
		]))
		#expect(await LinkSample.eventually { link.remoteNodes["laptop"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["laptop"])
		await link.stop()
	}

	@Test func newestSnapshotWins() async throws {
		let (link, _) = await startedLink()
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "studio", sessions: ["new"], at: 20))]))
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "studio", sessions: ["old"], at: 10))]))
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "laptop"))]))
		#expect(await LinkSample.eventually { link.remoteNodes["laptop"] != nil })
		#expect(link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["new"])
		await link.stop()
	}

	@Test func nearbyWinsWhileConnectedThenTheNewerCloudSnapshotIsListed() async throws {
		let (link, transport) = await startedLink()
		try nearby(LinkSample.snapshot(node: "studio", sessions: ["live"], at: 10), on: transport)
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == true })
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "studio", sessions: ["cloud"], at: 20))]))
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "laptop"))]))
		#expect(await LinkSample.eventually { link.remoteNodes["laptop"] != nil })
		#expect(link.remoteNodes["studio"]?.source == .nearby)
		#expect(link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["live"])

		transport.emit(.peerDisconnected(LinkSample.peer("p1", state: .disconnected)))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.source == .cloud })
		#expect(link.remoteNodes["studio"]?.isConnected == false)
		#expect(link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["cloud"])
		await link.stop()
	}

	@Test func olderCloudSnapshotDoesNotReplaceANearbyOne() async throws {
		let (link, transport) = await startedLink()
		try nearby(LinkSample.snapshot(node: "studio", sessions: ["live"], at: 30), on: transport)
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == true })
		transport.emit(.peerDisconnected(LinkSample.peer("p1", state: .disconnected)))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == false })
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "studio", sessions: ["cloud"], at: 10))]))
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "laptop"))]))
		#expect(await LinkSample.eventually { link.remoteNodes["laptop"] != nil })
		#expect(link.remoteNodes["studio"]?.source == .nearby)
		#expect(link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["live"])
		await link.stop()
	}

	@Test func publishDateInTheFutureCountsAsNow() async throws {
		let (link, _) = await startedLink()
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "studio"), updatedAt: .now.addingTimeInterval(3_600))]))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil })
		#expect(try #require(link.remoteNodes["studio"]).receivedAt <= .now)
		await link.stop()
	}
}
