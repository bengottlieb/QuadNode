import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// An iPhone or iPad running the remote client publishes a snapshot (Macs route to it by it) but isn't a Mac: it isn't
/// listed among the user's Macs and doesn't count as a connected Mac.
@MainActor struct NodeLinkRemoteClientTests {
	let transports = FakeTransports()

	@Test func aRemoteClientIsKeptForRoutingButNeitherListedNorCounted() async throws {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		let transport = transports.last!
		transport.emit(.peerConnected(LinkSample.peer("mac")))
		transport.emit(.peerConnected(LinkSample.peer("phone")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 2) })

		var phone = LinkSample.snapshot(node: "duo", sessions: [])
		phone.node.isRemoteClient = true
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio")), from: LinkSample.peer("mac")))
		transport.emit(.messageReceived(try LinkSample.message(phone), from: LinkSample.peer("phone")))
		#expect(await LinkSample.eventually { link.remoteNodes["duo"] != nil && link.remoteNodes["studio"] != nil })
		#expect(link.sortedRemoteNodes.map(\.id) == ["studio"])
		#expect(link.state == .on(connectedNodes: 1))
		// Still reachable: commands and follows to it go over the local network.
		guard case .nearby(let peer) = link.route(to: "duo") else { Issue.record("no route to the phone"); return }
		#expect(peer.id == LinkSample.peer("phone").id)
		await link.stop()
	}
}
