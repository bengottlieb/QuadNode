import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// Sharing keeps the Mac awake on AC power, and its power (going to sleep, waking) goes out in the snapshot at once.
@MainActor struct NodeLinkPowerTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()
	let monitor = FakePowerMonitor()
	let assertion = FakeSleepAssertion()

	/// Both intervals are a minute, so anything sent within a test after the first send went out immediately.
	private func startedLink() async -> NodeLink {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud, broadcastInterval: .seconds(60), cloudInterval: .seconds(60), cloudSettleDelay: .zero, powerMonitor: monitor, sleepAssertion: assertion)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn && link.cloudState == .on && monitor.isListening })
		return link
	}

	@Test func keepsAwakeWhileSharingOnACPower() async {
		let link = await startedLink()
		#expect(link.power == nil && !assertion.isHeld)
		monitor.emit(.source(.ac))
		#expect(await LinkSample.eventually { assertion.isHeld })
		#expect(link.power == NodePower(source: "ac", isKeptAwake: true))
		monitor.emit(.source(.battery))
		#expect(await LinkSample.eventually { !assertion.isHeld })
		#expect(link.power == NodePower(source: "battery", isKeptAwake: false))
		monitor.emit(.source(.ac))
		#expect(await LinkSample.eventually { assertion.isHeld })
		await link.stop()
		#expect(!assertion.isHeld && link.power == nil)
		#expect(assertion.log == ["begin", "end", "begin", "end"])
	}

	@Test func sleepAndWakePublishAtOnce() async throws {
		let link = await startedLink()
		let transport = try #require(transports.last)
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 1) })
		monitor.emit(.source(.ac))
		#expect(await LinkSample.eventually { link.power != nil })
		link.publish(LinkSample.snapshot())
		#expect(await LinkSample.eventually { transport.sent.count == 1 && cloud.published.count == 1 })

		monitor.emit(.willSleep)
		#expect(await LinkSample.eventually { transport.sent.count == 2 && cloud.published.count == 2 })
		let asleep = try #require(transport.sent[1].snapshot.power)
		#expect(asleep.asleepSince != nil && asleep.isKeptAwake && asleep.source == "ac")
		#expect(cloud.publishedSnapshots[1].power?.asleepSince != nil)
		#expect(transport.sent[1].snapshot.sessions == transport.sent[0].snapshot.sessions)

		monitor.emit(.didWake)
		#expect(await LinkSample.eventually { transport.sent.count == 3 && cloud.published.count == 3 })
		#expect(transport.sent[2].snapshot.power == NodePower(source: "ac", isKeptAwake: true))
		#expect(cloud.publishedSnapshots[2].power?.asleepSince == nil)
		await link.stop()
	}

	@Test func sourceChangeRepublishesTheLatestSnapshot() async throws {
		let link = await startedLink()
		let transport = try #require(transports.last)
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 1) })
		link.publish(LinkSample.snapshot())
		#expect(await LinkSample.eventually { transport.sent.count == 1 })
		#expect(transport.sent[0].snapshot.power == nil)
		monitor.emit(.source(.battery))
		// The usual cadence: it waits for the broadcast interval rather than going out at once.
		try await Task.sleep(for: .milliseconds(200))
		#expect(transport.sent.count == 1)
		#expect(link.power?.isOnBattery == true)
		#expect(link.localSnapshot?.power?.isOnBattery == true && link.pendingBroadcast != nil)
		await link.stop()
	}

	@Test func loadChangeRepublishesAtTheUsualCadenceAndStopClearsIt() async throws {
		let link = await startedLink()
		let transport = try #require(transports.last)
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 1) })
		link.publish(LinkSample.snapshot())
		#expect(await LinkSample.eventually { transport.sent.count == 1 })
		let load = NodeLoad(cpuPercent: 40, availableMemoryBytes: 9 << 30, totalMemoryBytes: 32 << 30)
		monitor.emit(.load(load))
		#expect(await LinkSample.eventually { link.load == load })
		#expect(link.localSnapshot?.load == load && link.pendingBroadcast != nil && transport.sent.count == 1)
		await link.stop()
		#expect(link.load == nil)
	}

	@Test func noMonitorMeansNoPowerAndNoAssertion() async {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		#expect(link.power == nil)
		await link.stop()
	}
}
