import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// Starting, stopping and restarting, and where the key comes from.
@MainActor struct NodeLinkLifecycleTests {
	let transports = FakeTransports()

	private func link(keys: some NodeLinkKeySource = FixedNodeLinkKey(LinkSample.key)) -> NodeLink {
		NodeLink(nodeInfo: { LinkSample.local }, keys: keys, makeTransport: transports.make, keyRetryInterval: .seconds(60))
	}

	@Test func startStopRestart() async throws {
		let link = link()
		#expect(link.state == .off)
		link.start()
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 0) })
		#expect(link.node == LinkSample.local)
		let first = try #require(transports.last)
		#expect(first.isStarted && first.key == LinkSample.key)
		first.emit(.peerConnected(LinkSample.peer("p1")))
		first.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio")), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == true })

		await link.stop()
		#expect(link.state == .off)
		#expect(first.isStopped)
		#expect(await LinkSample.eventually { first.streamEnded })
		#expect(link.remoteNodes["studio"]?.isConnected == false)

		link.start()
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		#expect(transports.made.count == 2)
		await link.restart()
		#expect(await LinkSample.eventually { link.state.isOn })
		#expect(transports.made.count == 3)
		#expect(transports.made[1].isStopped && !transports.made[2].isStopped)
		await link.stop()
	}

	@Test func unavailableWithoutAKey() async {
		let link = link(keys: ScriptedKeys(cached: nil, current: nil))
		link.start()
		#expect(await LinkSample.eventually { link.state == .unavailable(reason: "Sign in to iCloud.") })
		#expect(transports.made.isEmpty)
		await link.stop()
		#expect(link.state == .off)
	}

	@Test func cachedKeyWorksOffline() async {
		let link = link(keys: ScriptedKeys(cached: LinkSample.key, current: nil))
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		#expect(transports.made.map(\.key) == [LinkSample.key])
		await link.stop()
	}

	@Test func accountChangeReopensWithTheNewKey() async {
		let newKey = Data(repeating: 9, count: 32)
		let link = link(keys: ScriptedKeys(cached: LinkSample.key, current: newKey))
		link.start()
		#expect(await LinkSample.eventually { transports.made.count == 2 && link.state.isOn })
		#expect(transports.made.map(\.key) == [LinkSample.key, newKey])
		#expect(transports.made[0].isStopped && !transports.made[1].isStopped)
		await link.stop()
	}

	@Test func transportThatFailsToStartReportsWhy() async {
		transports.failsToStart = true
		let link = link()
		link.start()
		#expect(await LinkSample.eventually { link.state == .unavailable(reason: NearbyError.missingBonjourServices.localizedDescription) })
		await link.stop()
	}

	@Test func transportStoppingByItselfReportsWhy() async {
		let link = link()
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		transports.last?.emit(.error(.failedToStartAdvertising("Local network access denied")))
		transports.last?.emit(.stopped)
		#expect(await LinkSample.eventually { if case .unavailable = link.state { true } else { false } })
		#expect(link.state == .unavailable(reason: NearbyError.failedToStartAdvertising("Local network access denied").localizedDescription))
		await link.stop()
	}
}
