import Foundation
import QuadModels
import QuadSessions

#if DEBUG
	/// Sample sessions for `-demo` (see `DemoFixtures.sessions`).
	struct DemoSessionStore: SessionStore {
		func sessions() async throws -> [SessionSummary] {
			DemoFixtures.sessions(now: .now)
		}

		func entries(for session: SessionSummary) async throws -> [TranscriptEntry] {
			guard session.id == DemoTour.sessionId else { return DemoFixtures.entries(DemoFixtures.transcript) }
			return DemoTour.entries(start: session.modified.addingTimeInterval(-3_000))
		}

		/// Never yields; stays open like a quiet live session until cancelled.
		func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> {
			AsyncThrowingStream { _ in }
		}

		func liveSessions() async throws -> [LiveSessionRecord] { [] }

		func processStatuses(for sessions: [SessionSummary]) async -> [String: SessionProcessStatus] {
			DemoFixtures.processStatuses(now: .now)
		}

		/// The desktop app's ids of the demo's desktop sessions (the links don't resolve to anything).
		func desktopSessions() async -> DesktopAppLink.Index {
			["demo-flaky": [.init(desktopId: "local_00000000-0000-4000-8000-00000000demo")], "demo-approve": [.init(desktopId: "local_00000000-0000-4000-8000-0000000000a2")], "demo-crashed": [.init(desktopId: "local_00000000-0000-4000-8000-0000000000a3")]]
		}
	}

	public extension Workspace {
		/// A workspace backed by fixtures (in-memory tags/pins/done; nothing is written; the guard counts as installed unless `guardInstalled` is false; one
		/// session moved to another Mac), with one hosted session
		/// resuming "Rename foo" that replays a recorded turn stopping at two permission requests.
		static func demo(guardInstalled: Bool = true) -> Workspace {
			let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
			// Shows Continue in QuadNode enabled for the idle desktop session (or, with `guardInstalled: false`, the link to the
			// guard's Settings) without reading the CLI's settings.
			workspace.isGuardInstalled = guardInstalled
			workspace.isGuardHelperCurrent = guardInstalled
			workspace.checksGuard = false
			// The meeting-notes session was moved to another Mac: its row says where, and Reclaim… shows under it.
			workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "demo-studio", nodeName: "Studio", state: .moved), for: "demo-notes")
			let history = TranscriptFold(history: Transcript(sessionId: "demo", entries: DemoFixtures.entries(DemoFixtures.transcript)).items)
			let hosted = HostedSession(workingDirectory: URL(filePath: "/Users/me/Projects/Demo"), title: "Rename foo (demo)", resumedSessionId: DemoFixtures.renameSessionId, history: history)
			workspace.add(hosted)
			Task {
				await hosted.run(DemoBackend())
				hosted.draft = DemoFixtures.prompt
				hosted.send()
			}
			return workspace
		}
	}
#endif
