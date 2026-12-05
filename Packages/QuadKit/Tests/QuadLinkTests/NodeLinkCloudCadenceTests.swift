import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The first iCloud publish waits for statuses to settle, and the zone is fetched on a schedule too.
@MainActor struct NodeLinkCloudCadenceTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()

	private func startedLink(interval: Duration = .seconds(60), settle: Duration = .zero) async -> NodeLink {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud, cloudInterval: interval, cloudSettleDelay: settle)
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .on })
		return link
	}

	@Test func firstPublishWaitsToSettleAndCarriesTheLatest() async throws {
		let link = await startedLink(settle: .milliseconds(300))
		let started = ContinuousClock.now
		link.publish(LinkSample.snapshot(phase: "inactive"))
		try await Task.sleep(for: .milliseconds(100))
		#expect(cloud.published.isEmpty)
		link.publish(LinkSample.snapshot(phase: "inFlight"))
		#expect(await LinkSample.eventually { cloud.published.count == 1 })
		#expect(cloud.published[0].at - started >= .milliseconds(250))
		#expect(cloud.publishedSnapshots[0].sessions[0].phase == "inFlight")
		await link.stop()
	}

	@Test func fetchesTheZoneEveryIntervalWhileOn() async throws {
		let link = await startedLink(interval: .milliseconds(50))
		#expect(await LinkSample.eventually { cloud.refreshCount >= 2 })
		await link.stop()
		let stopped = cloud.refreshCount
		try await Task.sleep(for: .milliseconds(200))
		#expect(cloud.refreshCount == stopped)
	}

	@Test func scheduledFetchFindsANodeThatAppearedWhileRunning() async throws {
		let link = await startedLink(interval: .milliseconds(50))
		#expect(await LinkSample.eventually { cloud.refreshCount >= 1 })
		#expect(link.remoteNodes.isEmpty)
		cloud.zone = [try FakeCloud.record(LinkSample.snapshot(node: "studio")), try FakeCloud.record(LinkSample.snapshot(node: LinkSample.local.id))]
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["studio"])
		#expect(link.remoteNodes["studio"]?.source == .cloud && link.remoteNodes["studio"]?.isConnected == false)
		await link.stop()
	}

	@Test func noScheduledFetchBeforeTheInterval() async throws {
		let link = await startedLink(interval: .seconds(60))
		try await Task.sleep(for: .milliseconds(100))
		#expect(cloud.refreshCount == 0)
		await link.stop()
	}
}
