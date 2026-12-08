import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadLink
@testable import QuadUI

/// A box's choice on a session on another Mac goes there exactly as a typed prompt would (`RemoteSendMode`), so it is
/// offered only when the composer could send, and to a session another app has open it continues it in QuadNode there.
@MainActor struct WrapUpResponderTests {
	static let key = TranscriptFollowKey(nodeID: "studio", sessionID: "s1")

	static func setUp(_ state: SessionLiveState?) throws -> (NodeLink, RemoteSession) {
		let link = NodeLink(nodeInfo: { NodeInfo(id: "here", name: "Here", appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), mirror: TranscriptMirror(directory: FileManager.default.temporaryDirectory.appending(path: "WrapUpResponderTests-\(UUID().uuidString)")))
		link.liveStates[key] = state
		let session = try #require(RemoteSession.summaries(from: [RemoteFixtures.node("studio", sessions: [RemoteFixtures.session("s1")])]).first)
		return (link, try #require(session.remote))
	}

	@Test func noChoicesWhileTheSessionCanOnlyBeFollowed() throws {
		let (none, remote) = try Self.setUp(nil)
		#expect(WrapUpResponder(nodeLink: none, remote: remote) == nil, "no live state yet")
		let (blocked, _) = try Self.setUp(SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: .notHosted, takeOver: .blocked(reason: "Session is working in Claude")))
		#expect(WrapUpResponder(nodeLink: blocked, remote: remote) == nil)
		#expect(WrapUpResponder(nodeLink: nil, remote: remote) == nil)
	}

	@Test func anotherAppsSessionIsAnsweredByTakingItOver() throws {
		let (link, remote) = try Self.setUp(SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: .notHosted, takeOver: .available))
		let responder = try #require(WrapUpResponder(nodeLink: link, remote: remote))
		#expect(responder.isEnabled && responder.caption == nil, "the remote composer's caption says where it goes")
	}

	@Test func aChoiceIsSentAndTrackedForThatSession() throws {
		let (link, remote) = try Self.setUp(SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: nil, isTurnRunning: true))
		let responder = try #require(WrapUpResponder(nodeLink: link, remote: remote))
		#expect(!responder.isEnabled, "the buttons stay off while a turn runs there")
		let id = try #require(responder.send("Delete them"))
		#expect(link.sentCommands[id]?.key == Self.key)
		#expect(responder.status(id) == .problem("Couldn't reach Studio."), "this test's link reaches no Mac")
	}
}
