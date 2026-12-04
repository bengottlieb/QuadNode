import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// When the link publishes to iCloud, and that it doesn't while sharing is off.
@MainActor struct NodeLinkCloudPublishingTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()

	private func link(interval: Duration = .milliseconds(300), retry: Duration = .seconds(60)) -> NodeLink {
		NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud, cloudInterval: interval, cloudSettleDelay: .zero, keyRetryInterval: retry)
	}

	private func startedLink(interval: Duration = .milliseconds(300)) async -> NodeLink {
		let link = link(interval: interval)
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .on })
		return link
	}

	@Test func publishesOnceAtStartThenOnlyChanges() async throws {
		let link = await startedLink(interval: .milliseconds(50))
		#expect(cloud.startedNodeIDs == [LinkSample.local.id])
		link.publish(LinkSample.snapshot(at: 0))
		#expect(await LinkSample.eventually { cloud.published.count == 1 })
		#expect(cloud.published[0].record.nodeID == LinkSample.local.id)
		// Only `generatedAt` differs: nothing new to publish.
		link.publish(LinkSample.snapshot(at: 30))
		try await Task.sleep(for: .milliseconds(200))
		#expect(cloud.published.count == 1)
		link.publish(LinkSample.snapshot(phase: "inFlight", at: 31))
		#expect(await LinkSample.eventually { cloud.published.count == 2 })
		#expect(cloud.publishedSnapshots[1].sessions[0].phase == "inFlight")
		await link.stop()
	}

	@Test func rateLimitPublishesTheLatest() async {
		let link = await startedLink()
		link.publish(LinkSample.snapshot(sessions: ["a"]))
		#expect(await LinkSample.eventually { cloud.published.count == 1 })
		link.publish(LinkSample.snapshot(sessions: ["b"]))
		link.publish(LinkSample.snapshot(sessions: ["c"]))
		#expect(await LinkSample.eventually { cloud.published.count == 2 })
		#expect(cloud.publishedSnapshots.map { $0.sessions[0].id } == ["a", "c"])
		#expect(cloud.published[1].at - cloud.published[0].at >= .milliseconds(250))
		await link.stop()
	}

	@Test func defaultIntervalIsMinutes() {
		#expect(NodeLink.defaultCloudInterval >= .seconds(60))
	}

	@Test func turningSharingBackOnPublishesAgain() async {
		let link = await startedLink(interval: .seconds(60))
		link.publish(LinkSample.snapshot())
		#expect(await LinkSample.eventually { cloud.published.count == 1 })
		await link.stop()
		link.start()
		#expect(await LinkSample.eventually { cloud.published.count == 2 })
		#expect(cloud.publishedSnapshots[1] == cloud.publishedSnapshots[0])
		await link.stop()
	}

	@Test func nothingWhileSharingIsOff() async throws {
		let link = link(interval: .milliseconds(10))
		link.publish(LinkSample.snapshot())
		try await Task.sleep(for: .milliseconds(100))
		#expect(cloud.startedNodeIDs.isEmpty && cloud.published.isEmpty)
		#expect(link.cloudState == .off && !link.isPublishing)

		link.start()
		#expect(await LinkSample.eventually { cloud.published.count == 1 })
		await link.stop()
		#expect(cloud.stopCount == 1)
		#expect(link.cloudState == .off && !link.isPublishing)
		link.publish(LinkSample.snapshot(sessions: ["new"]))
		try await Task.sleep(for: .milliseconds(100))
		#expect(cloud.published.count == 1)
	}

	/// Off and straight back on while iCloud is still starting: the transport ends up started, never stopped after it.
	@Test func turningBackOnDuringAStartKeepsICloudOn() async {
		cloud.startDelay = .milliseconds(200)
		let link = link()
		link.start()
		#expect(await LinkSample.eventually { cloud.startCalls == 1 })
		let stopping = Task { await link.stop() }
		#expect(await LinkSample.eventually { link.cloudState == .off })
		link.start()
		await stopping.value
		#expect(await LinkSample.eventually { link.cloudState == .on })
		try? await Task.sleep(for: .milliseconds(50))
		#expect(cloud.log.last == "started")
		await link.stop()
		#expect(cloud.log.last == "stopped")
	}

	@Test func iCloudWorksWithoutTheLocalNetwork() async {
		transports.failsToStart = true
		let link = await startedLink()
		#expect(!link.state.isOn)
		#expect(link.isPublishing)
		link.publish(LinkSample.snapshot())
		#expect(await LinkSample.eventually { cloud.published.count == 1 })
		await link.stop()
	}

	@Test func unavailableICloudIsReportedAndRetried() async {
		cloud.failsToStart = true
		let link = link(retry: .milliseconds(50))
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .unavailable(reason: NodeLinkUnavailable.signIn.reason) })
		#expect(link.state.isOn)
		cloud.failsToStart = false
		#expect(await LinkSample.eventually { link.cloudState == .on })
		cloud.emit(.synced(error: "iCloud is busy."))
		#expect(await LinkSample.eventually { link.cloudState == .unavailable(reason: "iCloud is busy.") })
		cloud.emit(.synced(error: nil))
		#expect(await LinkSample.eventually { link.cloudState == .on })
		await link.stop()
	}
}
