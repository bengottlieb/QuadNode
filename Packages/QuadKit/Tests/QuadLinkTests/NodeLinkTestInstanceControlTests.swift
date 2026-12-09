import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// A test instance on another Mac, once its snapshot was refused, can't follow or control sessions here (moves are
/// refused by the same guard); a plain node sending the same gets its usual answer.
@MainActor struct NodeLinkTestInstanceControlTests {
	let transports = FakeTransports()

	private func startedLink() async throws -> (NodeLink, FakeTransport) {
		let link = NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make)
		link.start()
		#expect(await LinkSample.eventually { link.state.isOn })
		let transport = transports.last!
		for (peer, snapshot) in [("p-foreign", NodeLinkTestInstanceTests.testInstance("foreign", on: "laptop")), ("p-mac", LinkSample.snapshot(node: "studio"))] {
			transport.emit(.peerConnected(LinkSample.peer(peer)))
			transport.emit(.messageReceived(try LinkSample.message(snapshot), from: LinkSample.peer(peer)))
		}
		#expect(await LinkSample.eventually { link.remoteNodes["studio"] != nil && link.ignoredNodeIDs == ["foreign"] })
		return (link, transport)
	}

	@Test func aForeignTestInstanceCantFollow() async throws {
		let (link, transport) = try await startedLink()
		for (peer, follower) in [("p-foreign", "foreign"), ("p-mac", "studio")] {
			let follow = try TranscriptFollow(followerNodeID: follower, ownerNodeID: LinkSample.local.id, sessionID: "s1", cursor: nil).encoded()
			transport.emit(.messageReceived(TranscriptFollowMessage(follow: follow), from: LinkSample.peer(peer)))
		}
		// Nothing publishes "s1" here, so the plain node is told it's unavailable; the test instance hears nothing.
		#expect(await LinkSample.eventually { transport.messages.contains { $0 is TranscriptUnavailableMessage } })
		try await Task.sleep(for: .milliseconds(100))
		#expect(transport.messages.count { $0 is TranscriptUnavailableMessage } == 1)
		#expect(link.nodeByPeer[LinkSample.peer("p-foreign").id] == nil)
		await link.stop()
	}

	@Test func aForeignTestInstanceCantControl() async throws {
		let (link, transport) = try await startedLink()
		for (peer, sender) in [("p-foreign", "foreign"), ("p-mac", "studio")] {
			let command = try SessionCommand(senderNodeID: sender, ownerNodeID: LinkSample.local.id, sessionID: "s1", kind: .interrupt).encoded()
			transport.emit(.messageReceived(SessionCommandMessage(command: command), from: LinkSample.peer(peer)))
		}
		// Control is off here, so the plain node's command is rejected with a result; the test instance's isn't answered.
		#expect(await LinkSample.eventually { transport.messages.contains { $0 is SessionCommandResultMessage } })
		try await Task.sleep(for: .milliseconds(100))
		#expect(transport.messages.count { $0 is SessionCommandResultMessage } == 1)
		await link.stop()
	}
}
