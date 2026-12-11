import Foundation
import Testing
import QuadLink
import QuadModels
@testable import QuadUI

/// "Take Over" on a session another app has open on its Mac (docs/protocol.md §7): shown, enabled, disabled with the
/// reason or in progress from the live state and the prompt-less `takeOver` sent, and what it says.
@MainActor struct RemoteTakeOverButtonTests {
	static func state(_ reason: SessionControlReason?, _ takeOver: SessionTakeOver? = nil) -> SessionLiveState {
		SessionLiveState(ownerNodeID: "studio", sessionID: "s1", reason: reason, takeOver: takeOver)
	}

	@Test func phaseFollowsTheLiveState() {
		#expect(RemoteTakeOverPhase(Self.state(.notHosted, .available), sent: nil, nodeName: "Studio") == .available)
		#expect(RemoteTakeOverPhase(Self.state(.notHosted, .blocked(reason: "Session is working in Terminal")), sent: nil, nodeName: "Studio") == .blocked("Session is working in Terminal"))
		#expect(RemoteTakeOverPhase(Self.state(.notHosted, .blocked(reason: "")), sent: nil, nodeName: "Studio") == .blocked("Studio can't run it in QuadNode right now."))
		#expect(RemoteTakeOverPhase(Self.state(.notHosted), sent: nil, nodeName: "Studio") == nil, "no other app has it open, or an older owner")
		#expect(RemoteTakeOverPhase(Self.state(nil), sent: nil, nodeName: "Studio") == nil, "hosted: the normal controls")
		#expect(RemoteTakeOverPhase(Self.state(.notRunning), sent: .sending, nodeName: "Studio") == nil, "starting there: no button")
		#expect(RemoteTakeOverPhase(Self.state(.controlOff, .available), sent: nil, nodeName: "Studio") == nil)
	}

	@Test func inProgressFromSendingUntilHosted() {
		let available = Self.state(.notHosted, .available)
		#expect(RemoteTakeOverPhase(available, sent: .sending, nodeName: "Studio") == .inProgress)
		#expect(RemoteTakeOverPhase(available, sent: .done, nodeName: "Studio") == .inProgress, "done, the live state not yet hosted")
		#expect(RemoteTakeOverPhase(Self.state(.notHosted, .blocked(reason: "Busy")), sent: .sending, nodeName: "Studio") == .inProgress)
		#expect(RemoteTakeOverPhase(available, sent: .rejected(.takeOverRefused, detail: "Busy"), nodeName: "Studio") == .available)
		#expect(RemoteTakeOverPhase(available, sent: .noAnswer, nodeName: "Studio") == .available)
		#expect(RemoteTakeOverPhase(available, sent: .unreachable, nodeName: "Studio") == .available)
	}

	@Test func textNamesTheMac() {
		#expect(RemoteControlText.takeOverHelp(.available, nodeName: "Studio") == "Run it in QuadNode on Studio.")
		#expect(RemoteControlText.takeOverHelp(.blocked("Session is working in Terminal"), nodeName: "Studio") == "Session is working in Terminal")
		#expect(RemoteControlText.problem(.rejected(.takeOverRefused, detail: "Session is working in Terminal"), nodeName: "Studio", takingOver: true) == "Couldn't continue it in QuadNode on Studio: Session is working in Terminal")
	}

	/// An owner that predates `takeOver` answers `notHosted` (or `unknownCommand` for a session it hosts by then).
	@Test func anOlderOwnersRejectionSaysItMayNeedANewerQuadNode() {
		let older = "Couldn't take it over in QuadNode on Studio. It may not be open there any more, or Studio may need a newer QuadNode."
		#expect(RemoteControlText.problem(.rejected(.notHosted, detail: nil), nodeName: "Studio", takingOver: true) == older)
		#expect(RemoteControlText.problem(.rejected(.unknownCommand, detail: "takeOver"), nodeName: "Studio", takingOver: true) == older)
		#expect(RemoteControlText.problem(.rejected(.notHosted, detail: nil), nodeName: "Studio") == "The session isn't running in QuadNode on Studio any more.")
	}

	@Test func theButtonSendsAPromptlessTakeOver() throws {
		let (link, _) = try WrapUpResponderTests.setUp(Self.state(.notHosted, .available))
		let id = link.sendCommand(.takeOver, to: WrapUpResponderTests.key)
		#expect(link.sentCommands[id]?.key == WrapUpResponderTests.key)
		#expect(RemoteTakeOverPhase(Self.state(.notHosted, .available), sent: link.sentCommands[id]?.status, nodeName: "Studio") == .available, "this test's link reaches no Mac: unreachable")
	}
}
