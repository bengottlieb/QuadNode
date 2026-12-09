import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// `NodeLink.color` goes into every published snapshot, and changing it republishes over Nearby and iCloud.
@MainActor struct NodeLinkColorTests {
	let transports = FakeTransports()
	let cloud = FakeCloud()

	private func startedLink() async -> (NodeLink, FakeTransport) {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud, broadcastInterval: .milliseconds(50), cloudInterval: .milliseconds(50), cloudSettleDelay: .zero)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn && link.cloudState == .on })
		let transport = transports.last!
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 1) })
		return (link, transport)
	}

	@Test func snapshotCarriesTheColorAndAChangeRepublishes() async throws {
		let (link, transport) = await startedLink()
		link.color = .orange
		link.publish(LinkSample.snapshot())
		#expect(await LinkSample.eventually { transport.sent.count == 1 && cloud.published.count == 1 })
		#expect(transport.sent[0].snapshot.node.color == .orange)
		#expect(cloud.publishedSnapshots[0].node.color == .orange)
		link.color = .teal
		#expect(await LinkSample.eventually { transport.sent.count == 2 && cloud.published.count == 2 })
		#expect(transport.sent[1].snapshot.node.color == .teal)
		#expect(cloud.publishedSnapshots[1].node.color == .teal)
		link.color = nil
		#expect(await LinkSample.eventually { transport.sent.count == 3 })
		#expect(transport.sent[2].snapshot.node.color == nil)
		// The app's next snapshot (no colour of its own) changes nothing.
		link.publish(LinkSample.snapshot(at: 5))
		try await Task.sleep(for: .milliseconds(150))
		#expect(transport.sent.count == 3)
		await link.stop()
	}
}
