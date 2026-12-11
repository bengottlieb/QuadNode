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

	@Test func aQuestionCardSaysWhyItCantBeAnswered() throws {
		let (none, remote) = try Self.setUp(nil)
		#expect(Self.reason(NextPromptRoute(nodeLink: nil, remote: remote)) == RemoteControlText.sharingOff)
		#expect(Self.reason(NextPromptRoute(nodeLink: none, remote: remote)) == MoveSessionText.waiting(for: "Studio") || Self.reason(NextPromptRoute(nodeLink: none, remote: remote)) == MoveSessionText.unreachable("Studio"))
		let (off, _) = try Self.setUp(SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: .controlOff))
		#expect(Self.reason(NextPromptRoute(nodeLink: off, remote: remote)) == "Control from other Macs is off on Studio.")
		let (blocked, _) = try Self.setUp(SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: .notHosted, takeOver: .blocked(reason: "Waiting for an answer in Claude")))
		#expect(Self.reason(NextPromptRoute(nodeLink: blocked, remote: remote)) == "Waiting for an answer in Claude")
	}

	@Test func aQuestionCardAnswersByTakingOverUnlessAnApprovalWaitsThere() throws {
		let (link, remote) = try Self.setUp(SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: .notHosted, takeOver: .available))
		#expect(NextPromptRoute.question(nodeLink: link, remote: remote, answering: "toolu_q1").responder?.isEnabled == true)
		let request = try JSONLines.decode(PermissionRequest.self, from: #"{"subtype":"can_use_tool","tool_name":"AskUserQuestion","input":{},"tool_use_id":"t1"}"#)
		let (waiting, _) = try Self.setUp(SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: nil, approvals: [SessionLiveState.Approval(requestID: "r1", request: request)]))
		#expect(Self.reason(NextPromptRoute.question(nodeLink: waiting, remote: remote, answering: "toolu_q1")) == RemoteControlText.answerThere("Studio"))
	}

	@Test func anOwnerWaitingOnThatQuestionOffersATakeOverToAnswerIt() throws {
		let blocked = SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: .notHosted, takeOver: .blocked(reason: "Waiting for an answer in Desktop app"), questionTakeOver: "toolu_q1")
		let (link, remote) = try Self.setUp(blocked)
		let responder = try #require(NextPromptRoute.question(nodeLink: link, remote: remote, answering: "toolu_q1").responder)
		#expect(responder.isEnabled && responder.caption == TakeOverBlocker.questionWarning(app: nil))
		let id = try #require(responder.send("My answer"))
		#expect(link.sentCommands[id]?.key == Self.key)
		#expect(Self.reason(NextPromptRoute.question(nodeLink: link, remote: remote, answering: "toolu_old")) == "Waiting for an answer in Desktop app", "another question: blocked as before")
		#expect(WrapUpResponder(nodeLink: link, remote: remote) == nil, "a wrap-up choice stays blocked")
	}

	static func reason(_ route: NextPromptRoute) -> String? {
		if case .unavailable(let reason) = route { reason } else { nil }
	}
}
