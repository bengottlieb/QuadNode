import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// Which route reaches another node: Nearby while connected, else iCloud while its snapshot there is fresh and awake.
@MainActor struct NodeLinkRoutingTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()

	private func startedLink() async -> (NodeLink, FakeTransport) {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud, cloudInterval: .seconds(60), cloudSettleDelay: .zero, cloudKeepAlive: .seconds(600))
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .on && link.state.isOn })
		return (link, transports.last!)
	}

	private func inCloud(_ node: String, publishedAgo seconds: TimeInterval, asleep: Bool = false) throws -> NodeCloudEvent {
		var snapshot = LinkSample.snapshot(node: node, at: Date.now.timeIntervalSince(LinkSample.start) - seconds)
		if asleep { snapshot.power = NodePower(source: NodePower.ac, isKeptAwake: false, asleepSince: .now) }
		return .received([NodeCloudRecord(nodeID: node, updatedAt: .now.addingTimeInterval(-seconds), snapshot: try snapshot.encoded())])
	}

	@Test func freshCloudNodeIsReachedThroughICloudAndNearbyWins() async throws {
		let (link, transport) = await startedLink()
		#expect(!link.canReach("studio"))
		cloud.emit(try inCloud("studio", publishedAgo: 60))
		#expect(await LinkSample.eventually { link.route(to: "studio").isCloud })
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio", at: 100)), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { if case .nearby = link.route(to: "studio") { true } else { false } })
		transport.emit(.peerDisconnected(LinkSample.peer("p1", state: .disconnected)))
		#expect(await LinkSample.eventually { link.route(to: "studio").isCloud })
		await link.stop()
		#expect(!link.canReach("studio"))
	}

	@Test func staleOrAsleepCloudNodeIsUnreachable() async throws {
		let (link, _) = await startedLink()
		// Fresh means published within the keep-alive plus one interval: 660 s here.
		cloud.emit(try inCloud("old", publishedAgo: 700))
		cloud.emit(try inCloud("asleep", publishedAgo: 10, asleep: true))
		cloud.emit(try inCloud("recent", publishedAgo: 600))
		#expect(await LinkSample.eventually { link.remoteNodes.count == 3 })
		#expect(!link.canReach("old"))
		#expect(!link.canReach("asleep"))
		#expect(link.route(to: "recent").isCloud)
		await link.stop()
	}

	@Test func cloudFollowWaitsWhileTheOwnerIsUnreachable() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		try nodes.write(0..<2)
		nodes.follower.start()
		#expect(await LinkSample.eventually { nodes.follower.cloudState == .on })
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(nodes.followed?.status == .unreachable)
		#expect(nodes.records(from: "follower").isEmpty)
		await nodes.stop()
	}
}
