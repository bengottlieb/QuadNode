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
			DemoFixtures.entries(DemoFixtures.transcript)
		}

		/// Never yields; stays open like a quiet live session until cancelled.
		func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> {
			AsyncThrowingStream { _ in }
		}

		func liveSessions() async throws -> [LiveSessionRecord] { [] }
	}

	public extension Workspace {
		/// A workspace backed by fixtures (in-memory tags/pins/done; nothing is written), with one chat
		/// resuming "Rename foo" that replays a recorded turn stopping at two permission requests.
		static func demo() -> Workspace {
			let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
			let history = ChatFold(history: Conversation(sessionId: "demo", entries: DemoFixtures.entries(DemoFixtures.transcript)).items)
			let chat = ChatModel(workingDirectory: URL(filePath: "/Users/me/Projects/Demo"), title: "Rename foo (demo)", resumedSessionId: DemoFixtures.renameSessionId, history: history)
			workspace.add(chat)
			Task {
				await chat.run(DemoBackend())
				chat.draft = DemoFixtures.prompt
				chat.send()
			}
			return workspace
		}
	}
#endif
