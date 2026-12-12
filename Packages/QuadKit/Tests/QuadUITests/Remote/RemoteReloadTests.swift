import Foundation
import Testing
import QuadLink
import QuadModels
import QuadSessions
@testable import QuadUI

/// A hosted session another app continued, controlled from another Mac (docs/protocol.md §7): what the owner tells other
/// Macs, what the follower's row and lines say, and Take Over sending a typed message along.
@MainActor struct RemoteReloadTests {
	@Test func rowAndLinesNameTheAppAndTheMac() {
		#expect(RemoteControlText.continuedElsewhere(.init(prompt: "hi", app: "desktop")) == "Desktop app continued this session — Reload to catch up")
		#expect(RemoteControlText.continuedElsewhere(.init(prompt: "hi", app: "someNewApp")) == "Another app continued this session — Reload to catch up")
		#expect(RemoteControlText.continuedElsewhere(.init(prompt: "hi")) == "Another app continued this session — Reload to catch up")
		#expect(RemoteControlText.reloadExplanation("Studio").contains("QuadNode on Studio"))
		#expect(RemoteControlText.problem(.rejected(.reloadFailed, detail: "Session is working in Desktop app"), nodeName: "Studio") == "Couldn't reload it on Studio: Session is working in Desktop app")
		#expect(RemoteControlText.problem(.rejected(.reloadFailed, detail: nil), nodeName: "Studio") == "Couldn't reload it on Studio.")
		#expect(RemoteControlText.problem(.rejected(.upToDate, detail: nil), nodeName: "Studio") == "It's already caught up on Studio.")
	}

	@Test func takeOverSaysItSendsTheTypedMessage() {
		#expect(RemoteControlText.takeOverHelp(.available, nodeName: "Studio", sendsDraft: true) == "Run it in QuadNode on Studio and send your message.")
		#expect(RemoteControlText.takeOverHelp(.available, nodeName: "Studio") == "Run it in QuadNode on Studio.")
		#expect(RemoteControlText.takeOverHelp(.blocked("Busy"), nodeName: "Studio", sendsDraft: true) == "Busy")
	}

	#if os(macOS)
		private func workspace(hosting fold: TranscriptFold) async -> Workspace {
			let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
			workspace.checksGuard = false
			await workspace.refresh()
			workspace.hostedSessions.append(HostedSession(workingDirectory: URL(filePath: "/tmp"), title: "Hosted", resumedSessionId: "s1", history: fold))
			return workspace
		}

		@Test func ownerReportsAGuardRefusalOnly() async throws {
			var refused = TranscriptFold()
			refused.appendUserText("Run the tests")
			for message in try TranscriptFoldBlockedTests.blocked(SessionGuard.blockReason) { refused.apply(message) }
			let behind = await workspace(hosting: refused)
			#expect(behind.remoteContinuedElsewhere("s1") == .init(prompt: "Run the tests"))
			#expect(behind.remoteContinuedElsewhere("other") == nil)
			var hooked = TranscriptFold()
			hooked.appendUserText("rm everything")
			for message in try TranscriptFoldBlockedTests.blocked("Not on my watch") { hooked.apply(message) }
			#expect(await workspace(hosting: hooked).remoteContinuedElsewhere("s1") == nil, "another hook's refusal: reloading doesn't help")
		}

		/// Nothing to catch up on: refused before anything is stopped.
		@Test func ownerRefusesAReloadThatIsNotNeeded() async {
			let current = await workspace(hosting: TranscriptFold())
			#expect(current.remoteContinuedElsewhere("s1") == nil)
			#expect(await current.reloadForAnotherMac("s1") == .rejected(.upToDate))
			#expect(await current.reloadForAnotherMac("other") == .rejected(.upToDate))
			#expect(current.hostedSessions.count == 1)
		}
	#endif
}
