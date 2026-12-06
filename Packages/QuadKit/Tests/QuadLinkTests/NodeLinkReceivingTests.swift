import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// What the link keeps of other nodes' snapshots.
@MainActor struct NodeLinkReceivingTests {
	let transports = FakeTransports()

	private func connectedLink() async -> (NodeLink, FakeTransport) {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		let transport = transports.last!
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.state == .on(connectedNodes: 1) })
		return (link, transport)
	}

	@Test func keepsTheLatestSnapshotPerNode() async throws {
		let (link, transport) = await connectedLink()
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio", sessions: ["a"], at: 10)), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil })
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio", sessions: ["b"], at: 20)), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["b"] })
		// An older snapshot of the same node arriving late doesn't replace the newer one.
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio", sessions: ["old"], at: 5)), from: LinkSample.peer("p1")))
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "laptop", at: 0)), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["laptop"] != nil })
		#expect(link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["b"])
		#expect(link.remoteNodes["studio"]?.isConnected == true)
		#expect(link.remoteNodes["studio"]?.source == .nearby)
		await link.stop()
	}

	/// A version-1 snapshot (an older build, under an id minted before ids came from the hardware) is ignored; newer
	/// versions are kept.
	@Test func ignoresSnapshotsBelowTheMinimumVersion() async throws {
		let (link, transport) = await connectedLink()
		for (node, version) in [("v1", 1), ("v2", 2), ("v3", 3)] {
			var snapshot = LinkSample.snapshot(node: node)
			snapshot.version = version
			transport.emit(.messageReceived(try LinkSample.message(snapshot), from: LinkSample.peer("p1")))
		}
		#expect(await LinkSample.eventually { link.remoteNodes["v3"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["v2", "v3"])
		await link.stop()
	}

	@Test func ignoresItsOwnSnapshot() async throws {
		let (link, transport) = await connectedLink()
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: LinkSample.local.id)), from: LinkSample.peer("p1")))
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "other")), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["other"] != nil })
		#expect(link.remoteNodes.keys.sorted() == ["other"])
		await link.stop()
	}

	@Test func disconnectKeepsTheSnapshotMarkedNotConnected() async throws {
		let (link, transport) = await connectedLink()
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio")), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == true })
		// A lost advertisement while the connection is still open changes nothing.
		transport.emit(.peerLost(LinkSample.peer("p1", state: .connected)))
		transport.emit(.peerDisconnected(LinkSample.peer("p1", state: .disconnected)))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == false })
		#expect(link.state == .on(connectedNodes: 0))
		#expect(link.remoteNodes["studio"]?.snapshot.sessions.map(\.id) == ["s1"])
		transport.emit(.peerConnected(LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"]?.isConnected == true })
		await link.stop()
	}

	@Test func ignoresUnreadablePayloadsAndKeepsRunning() async throws {
		let (link, transport) = await connectedLink()
		transport.emit(.messageReceived(NodeSnapshotMessage(snapshot: Data("not a snapshot".utf8)), from: LinkSample.peer("p1")))
		transport.emit(.messageReceived(NodeSnapshotMessage(snapshot: try LinkSample.snapshot(node: "future").encoded(), version: 99), from: LinkSample.peer("p1")))
		transport.emit(.error(.malformedMessage("bad envelope")))
		transport.emit(.messageReceived(try LinkSample.message(LinkSample.snapshot(node: "studio")), from: LinkSample.peer("p1")))
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil })
		#expect(link.remoteNodes.count == 1)
		#expect(link.state == .on(connectedNodes: 1))
		#expect(!transport.isStopped)
		await link.stop()
	}
}
