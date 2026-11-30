import Foundation
import QuadModels
import QuadSessions

#if DEBUG
	/// Sample sessions for `-demo`: three projects, one owned by another process (Live).
	struct DemoSessionStore: SessionStore {
		func sessions() async throws -> [SessionSummary] {
			let owner = try? JSONLines.decode(LiveSessionRecord.self, from: #"{"pid":4242,"sessionId":"demo-live","cwd":"/Users/me/Projects/Demo","status":"busy","entrypoint":"cli"}"#)
			let now = Date.now
			return [
				SessionSummary(id: "demo-live", fileURL: URL(filePath: "/dev/null"), cwd: "/Users/me/Projects/Demo", title: "Add unit tests for the parser", modified: now.addingTimeInterval(-60), owner: owner),
				SessionSummary(id: "11111111-2222-4333-8444-555555555555", fileURL: URL(filePath: "/dev/null"), cwd: "/Users/me/Projects/Demo", title: "Rename foo", modified: now.addingTimeInterval(-3_600)),
				SessionSummary(id: "demo-web", fileURL: URL(filePath: "/dev/null"), cwd: "/Users/me/Projects/Website", lastPrompt: "Fix the broken footer links", modified: now.addingTimeInterval(-86_400)),
				SessionSummary(id: "demo-notes", fileURL: URL(filePath: "/dev/null"), cwd: "/Users/me/Notes", title: "Summarize meeting notes", modified: now.addingTimeInterval(-5 * 86_400)),
			]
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
		/// A workspace backed by fixtures, with one chat replaying a recorded turn that stops at
		/// two permission requests.
		static func demo() -> Workspace {
			let workspace = Workspace(store: DemoSessionStore())
			let history = ChatFold(history: Conversation(sessionId: "demo", entries: DemoFixtures.entries(DemoFixtures.transcript)).items)
			let chat = ChatModel(workingDirectory: URL(filePath: "/Users/me/Projects/Demo"), title: "Rename foo (demo)", history: history)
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
