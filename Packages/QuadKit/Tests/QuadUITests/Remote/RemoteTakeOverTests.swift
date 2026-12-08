import Foundation
import Testing
import QuadLink
import QuadModels
import QuadSessions
@testable import QuadUI

/// Taking over a session another app has open on its Mac from another Mac (docs/protocol.md §7): what the owner tells
/// other Macs, and what the follower's composer sends and says.
@MainActor struct RemoteTakeOverTests {
	@Test func sendModeFollowsTheLiveState() {
		let hosted = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil)
		#expect(RemoteSendMode(hosted) == .prompt)
		#expect(RemoteSendMode(SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted, takeOver: .available)) == .takeOver)
		#expect(RemoteSendMode(SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted, takeOver: .blocked(reason: "Busy"))) == nil)
		#expect(RemoteSendMode(SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted)) == nil)
		#expect(RemoteSendMode(SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .controlOff, takeOver: .available)) == nil)
		#expect(RemoteSendMode.prompt.command("hi") == .prompt(text: "hi"))
		#expect(RemoteSendMode.takeOver.command("hi") == .takeOverPrompt(text: "hi"))
	}

	@Test func captionAndRefusalNameTheMac() {
		#expect(RemoteControlText.caption(.prompt, nodeName: "Studio") == nil)
		#expect(RemoteControlText.caption(.takeOver, nodeName: "Studio") == "Your prompt continues this session in QuadNode on Studio.")
		let refused = SentCommand.Status.rejected(.takeOverRefused, detail: "Session is working in Terminal")
		#expect(RemoteControlText.problem(refused, nodeName: "Studio") == "Couldn't continue it in QuadNode on Studio: Session is working in Terminal")
		#expect(RemoteControlText.problem(.rejected(.takeOverRefused, detail: nil), nodeName: "Studio") == "Couldn't continue it in QuadNode on Studio.")
	}

	#if os(macOS)
		private func demoWorkspace(guardInstalled: Bool) async -> Workspace {
			let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
			workspace.isGuardInstalled = guardInstalled
			workspace.checksGuard = false
			await workspace.refresh()
			return workspace
		}

		@Test func ownerOffersWhatContinueInQuadNodeWould() async {
			let workspace = await demoWorkspace(guardInstalled: true)
			#expect(workspace.remoteTakeOver("demo-flaky") == .available)
			#expect(workspace.remoteTakeOver("demo-live") == .blocked(reason: "Session is working in Terminal"))
			#expect(workspace.remoteTakeOver("demo-crashed") == nil)
			#expect(workspace.remoteTakeOver("no-such-session") == nil)
			let unguarded = await demoWorkspace(guardInstalled: false)
			#expect(unguarded.remoteTakeOver("demo-flaky") == .blocked(reason: TakeOverBlocker.guardNotInstalled.message))
		}
	#endif
}
