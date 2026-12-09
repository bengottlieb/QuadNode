import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// Forgetting another Mac: only one not connected and never this one; it leaves `remoteNodes`, the node cache and
/// every follow, and its iCloud record (that one only) is deleted while the iCloud side is on.
@MainActor struct NodeLinkForgetTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()
	let folder = FileManager.default.temporaryDirectory.appending(path: "NodeLinkForget-\(UUID().uuidString)")

	private func startedLink(cloud: FakeCloud?) async -> NodeLink {
		let mirror = TranscriptMirror(directory: folder.appending(path: "Mirrors"))
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud, cloudSettleDelay: .seconds(60), mirror: mirror, nodeCache: RemoteNodeCache(directory: folder))
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn && (cloud == nil || link.cloudState == .on) })
		return link
	}

	@Test func deletesExactlyThatRecordAndDropsTheNodeAndItsCacheEntry() async throws {
		let link = await startedLink(cloud: cloud)
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "leftover")), try FakeCloud.record(LinkSample.snapshot(node: "studio"))]))
		#expect(await LinkSample.eventually { link.remoteNodes["leftover"] != nil && link.remoteNodes["studio"] != nil })
		let key = TranscriptFollowKey(nodeID: "leftover", sessionID: "s1")
		link.startFollowing(key)
		link.startFollowing(key)
		#expect(link.followedTranscripts[key] != nil)

		#expect(await link.forget(nodeID: "leftover"))
		#expect(cloud.retired == ["leftover"])
		#expect(link.remoteNodes.keys.sorted() == ["studio"])
		#expect(link.followedTranscripts[key] == nil)
		#expect(RemoteNodeCache(directory: folder).load().map(\.id) == ["studio"])
		link.stopFollowing(key)
		await link.stop()
	}

	@Test func refusesAConnectedNodeAndThisOne() async throws {
		let link = await startedLink(cloud: cloud)
		let transport = try #require(transports.last)
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio")), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == true })

		#expect(!link.canForget(nodeID: "studio") && !link.canForget(nodeID: LinkSample.local.id) && !link.canForget(nodeID: "unknown"))
		#expect(await !link.forget(nodeID: "studio"))
		#expect(await !link.forget(nodeID: LinkSample.local.id))
		#expect(cloud.retired.isEmpty && link.remoteNodes["studio"] != nil)

		transport.emit(.peerDisconnected(LinkSample.peer("p1", state: .disconnected)))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == false })
		#expect(await link.forget(nodeID: "studio"))
		#expect(cloud.retired == ["studio"] && link.remoteNodes["studio"] == nil)
		await link.stop()
	}

	/// Without the iCloud side, the node is still dropped here (and from the cache); nothing is deleted.
	@Test func withoutICloudDropsItLocallyOnly() async throws {
		try RemoteNodeCache(directory: folder).save([RemoteNode(snapshot: LinkSample.snapshot(node: "leftover"), receivedAt: .now, source: .cloud, isConnected: false)])
		let link = await startedLink(cloud: nil)
		#expect(await LinkSample.eventually { link.remoteNodes["leftover"] != nil })
		#expect(await link.forget(nodeID: "leftover"))
		#expect(link.remoteNodes.isEmpty && cloud.retired.isEmpty)
		#expect(RemoteNodeCache(directory: folder).load().isEmpty)
		await link.stop()
	}
}
