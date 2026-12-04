import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// What the link sends, and when.
@MainActor struct NodeLinkPublishingTests {
	let transports = FakeTransports()

	private func startedLink(interval: Duration = .milliseconds(300)) async -> (NodeLink, FakeTransport) {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, broadcastInterval: interval)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		return (link, transports.last!)
	}

	@Test func unchangedSnapshotsAreNotResent() async throws {
		let (link, transport) = await startedLink(interval: .milliseconds(50))
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 1) })
		link.publish(LinkSample.snapshot(at: 0))
		#expect(await LinkSample.eventually { transport.sent.count == 1 })
		// Only `generatedAt` differs: nothing new to send.
		link.publish(LinkSample.snapshot(at: 30))
		try await Task.sleep(for: .milliseconds(200))
		#expect(transport.sent.count == 1)
		link.publish(LinkSample.snapshot(phase: "inFlight", at: 31))
		#expect(await LinkSample.eventually { transport.sent.count == 2 })
		#expect(transport.sent[1].snapshot.sessions[0].phase == "inFlight")
		await link.stop()
	}

	@Test func rateLimitSendsTheLatest() async {
		let (link, transport) = await startedLink()
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 1) })
		link.publish(LinkSample.snapshot(sessions: ["a"]))
		#expect(await LinkSample.eventually { transport.sent.count == 1 })
		link.publish(LinkSample.snapshot(sessions: ["b"]))
		link.publish(LinkSample.snapshot(sessions: ["c"]))
		#expect(await LinkSample.eventually { transport.sent.count == 2 })
		#expect(transport.sent.map { $0.snapshot.sessions[0].id } == ["a", "c"])
		#expect(transport.sent[1].at - transport.sent[0].at >= .milliseconds(250))
		await link.stop()
	}

	@Test func newlyConnectedNodeGetsTheCurrentSnapshot() async {
		let (link, transport) = await startedLink()
		link.publish(LinkSample.snapshot(sessions: ["a"]))
		try? await Task.sleep(for: .milliseconds(50))
		#expect(transport.sent.isEmpty)
		transport.emit(.peerConnected(LinkSample.peer("late")))
		#expect(await LinkSample.eventually { transport.sent.count == 1 })
		#expect(transport.sent[0].peer.rawValue == "late")
		#expect(transport.sent[0].snapshot.sessions.map(\.id) == ["a"])
		await link.stop()
	}

	@Test func eachConnectedNodeGetsTheBroadcast() async {
		let (link, transport) = await startedLink()
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		transport.emit(.peerConnected(LinkSample.peer("p2")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 2) })
		link.publish(LinkSample.snapshot())
		#expect(await LinkSample.eventually { transport.sent.count == 2 })
		#expect(Set(transport.sent.map(\.peer.rawValue)) == ["p1", "p2"])
		await link.stop()
	}
}
