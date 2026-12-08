#if os(macOS)
	import Foundation
	import Testing
	import QuadGuardCore
	import QuadLink
	import QuadModels
	import QuadSessions
	@testable import QuadUI

	/// The owner's side of moving a session (docs/protocol.md §9): availability, marks and what a given-up session
	/// can still do here.
	@MainActor struct WorkspaceMoveOwnerTests {
		private func demoWorkspace(guardInstalled: Bool = true, helperCurrent: Bool = true) async -> Workspace {
			let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
			workspace.isGuardInstalled = guardInstalled
			workspace.isGuardHelperCurrent = helperCurrent
			workspace.checksGuard = false
			await workspace.refresh()
			return workspace
		}

		@Test func availabilityFollowsTakeOverOrNothingRunningIt() async {
			let workspace = await demoWorkspace()
			#expect(workspace.moveAvailability(of: "demo-flaky") == .available)
			#expect(workspace.moveAvailability(of: "demo-notes") == .available)
			#expect(workspace.moveAvailability(of: "demo-live") == .blocked(reason: "Session is working in Terminal"))
			#expect(workspace.moveAvailability(of: "no-such-session") == nil)
			#expect(await demoWorkspace(guardInstalled: false).moveAvailability(of: "demo-notes") == .blocked(reason: MoveSessionText.guardOff))
			#expect(await demoWorkspace(helperCurrent: false).moveAvailability(of: "demo-notes") == .blocked(reason: MoveSessionText.guardOutdated))
			#expect(Workspace.moveAvailability(of: HostedSession(workingDirectory: nil)) == .available)
		}

		@Test func ownPendingMarkIsNotABlockerButGivingUpIs() async {
			let workspace = await demoWorkspace()
			workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "studio", nodeName: "Studio", state: .pending), for: "demo-notes")
			#expect(workspace.moveAvailability(of: "demo-notes") == .available)
			let notes = workspace.session("demo-notes")!
			#expect(workspace.canContinue(notes))
			workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "studio", nodeName: "Studio", state: .committed), for: "demo-notes")
			#expect(workspace.moveAvailability(of: "demo-notes") == nil)
			#expect(!workspace.canContinue(notes))
			#expect(!workspace.canDelete(notes))
			#expect(workspace.followableTranscript("demo-notes") == nil)
			workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "studio", nodeName: "Studio", state: .moved), for: "demo-flaky")
			#expect(workspace.remoteTakeOver("demo-flaky") == nil)
			#expect(!workspace.publishableSessions.contains { $0.id == "demo-flaky" })
			#expect(workspace.publishableSessions.contains { $0.id == "demo-notes" })
		}

		@Test func clearsOnlyItsOwnMark() async throws {
			let folders = MoveTestDirectories()
			defer { folders.remove() }
			let workspace = Workspace(store: DemoSessionStore())
			folders.enable(workspace)
			let id = UUID()
			try await workspace.writeMovedMark(SessionMoveMark(moveID: id, targetNodeID: "studio", targetNodeName: "Studio", state: .pending, snapshotSize: 0), for: "s")
			let store = GuardStore(directory: folders.guardFolder)
			#expect(store.movedMark(sessionId: "s")?.moveID == id)
			#expect(workspace.movedAway["s"]?.state == .pending)
			await workspace.clearMovedMark(for: "s", moveID: UUID())
			#expect(store.movedMark(sessionId: "s")?.moveID == id)
			#expect(workspace.movedAway["s"]?.moveID == id)
			await workspace.clearMovedMark(for: "s", moveID: id)
			#expect(store.movedMark(sessionId: "s") == nil)
			#expect(workspace.movedAway["s"] == nil)
		}

		@Test func launchClearsStalePendingMarksAndKeepsTheRest() throws {
			let folders = MoveTestDirectories()
			defer { folders.remove() }
			let store = GuardStore(directory: folders.guardFolder)
			for (id, state) in [("p", MovedMark.State.pending), ("c", .committed), ("m", .moved)] {
				try store.writeMovedMark(MovedMark(moveID: UUID(), targetNodeID: "studio", targetNodeName: "Studio", state: state, snapshotSize: 1), sessionId: id)
			}
			let workspace = Workspace(store: DemoSessionStore())
			folders.enable(workspace)
			#expect(store.movedMark(sessionId: "p") == nil)
			#expect(store.movedMark(sessionId: "c")?.state == .committed)
			#expect(workspace.movedAway["p"] == nil)
			#expect(workspace.movedAway["c"]?.state == .committed)
			#expect(workspace.movedAway["m"]?.state == .moved)
		}
	}
#endif
