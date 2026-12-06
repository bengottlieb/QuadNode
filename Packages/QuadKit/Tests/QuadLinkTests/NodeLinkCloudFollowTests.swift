import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// Following a transcript through iCloud end to end, over the in-memory hub (docs/protocol.md §8).
@MainActor struct NodeLinkCloudFollowTests {
	@Test func followThroughCloudDeliversBackfillAndLaterLines() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		try nodes.write(0..<5)
		try await nodes.connectThroughCloud()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 5 })
		#expect(nodes.followed?.status == .live && nodes.followed?.isThroughICloud == true)
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))
		#expect(nodes.owner.servedFollows[LinkedNodes.served]?.isCloud == true)

		try nodes.write(5..<9)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 9 })
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))
		await nodes.stop()
	}

	@Test func requestsArePolledWithoutPushes() async throws {
		let hub = FakeCloudHub()
		hub.pushes = false
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: hub)
		try nodes.write(0..<3)
		try await nodes.connectThroughCloud()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 3 })
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))
		await nodes.stop()
	}

	@Test func transferZoneIsFetchedOnlyByANodeFollowingThroughCloud() async throws {
		let hub = FakeCloudHub()
		let bystanderCloud = FakeCloud(hub: hub)
		let bystander = NodeLink(nodeInfo: { NodeInfo(id: "bystander", name: "Mini", appVersion: "1.0") }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: FakeTransports().make, cloud: bystanderCloud, cloudSettleDelay: .zero, followSettings: LinkedNodes.cloudSettings())
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: hub)
		try nodes.write(0..<4)
		bystander.start()
		try await nodes.connectThroughCloud()
		// Before anything is followed, nobody fetches the transfer zone.
		try await Task.sleep(for: .milliseconds(150))
		#expect(nodes.followerCloud?.transferFetchCount == 0)
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 4 })
		try nodes.write(4..<6)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 6 })
		#expect(nodes.followerCloud!.transferFetchCount > 0)
		#expect(nodes.ownerCloud?.transferFetchCount == 0)
		#expect(bystanderCloud.transferFetchCount == 0)
		#expect(bystanderCloud.requestFetchCount > 0)

		// Once the follow is closed, the follower stops fetching it too.
		nodes.follower.stopFollowing(LinkedNodes.key)
		let fetched = nodes.followerCloud!.transferFetchCount
		try nodes.write(6..<8)
		try await Task.sleep(for: .milliseconds(200))
		#expect(nodes.followerCloud?.transferFetchCount == fetched)
		await bystander.stop()
		await nodes.stop()
	}

	@Test func ownerDeletesAcknowledgedChunksAndEverythingWhenTheFollowEnds() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		try nodes.write(0..<5)
		try await nodes.connectThroughCloud()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 5 })
		try nodes.write(5..<7)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 7 })
		// The acks reach the owner, which deletes every chunk before the cursor.
		#expect(await LinkSample.eventually { nodes.owner.servedFollows[LinkedNodes.served]?.acknowledged == 7 })
		#expect(await LinkSample.eventually { nodes.records(from: "owner", .chunk).isEmpty })
		#expect(nodes.records(from: "owner", .feedHead).count == 1)
		#expect(nodes.records(from: "follower", .follow).count == 1)

		nodes.follower.stopFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.owner.servedFollows.isEmpty })
		#expect(await LinkSample.eventually { nodes.records(from: "owner").isEmpty && nodes.records(from: "follower").isEmpty })
		await nodes.stop()
	}

	@Test func followMovesFromNearbyToCloudAndBackWithoutLosingOrRepeatingLines() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		try nodes.write(0..<3)
		try await nodes.connect()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 3 })
		#expect(nodes.followed?.isThroughICloud == false)

		// The Macs lose the local network; the owner is still in iCloud.
		nodes.showOwnerInCloud()
		nodes.ownerTransport.emit(.peerDisconnected(LinkSample.peer("follower-peer", state: .disconnected)))
		nodes.followerTransports.last!.emit(.peerDisconnected(LinkSample.peer("owner-peer", state: .disconnected)))
		#expect(await LinkSample.eventually { nodes.followed?.isThroughICloud == true })
		try nodes.write(3..<6)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 6 })
		#expect(nodes.owner.servedFollows[LinkedNodes.served]?.isCloud == true)

		// Back on the same network: Nearby wins again, and the marker record goes.
		nodes.ownerTransport.emit(.peerConnected(LinkSample.peer("follower-peer")))
		nodes.followerTransports.last!.emit(.peerConnected(LinkSample.peer("owner-peer")))
		#expect(await LinkSample.eventually { nodes.followed?.isThroughICloud == false })
		try nodes.write(6..<8)
		#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 8 })
		#expect(await LinkSample.eventually { nodes.owner.servedFollows[LinkedNodes.served]?.isCloud == false })
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))
		#expect(await LinkSample.eventually { nodes.records(from: "follower", .follow).isEmpty && nodes.records(from: "owner", .chunk).isEmpty })
		await nodes.stop()
	}
}
