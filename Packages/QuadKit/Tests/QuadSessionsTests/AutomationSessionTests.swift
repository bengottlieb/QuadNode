import Foundation
import Testing
@testable import QuadSessions

struct AutomationSessionTests {
	@Test func classifiesSessionStartsFromProvenance() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let cache = URL.cachesDirectory.appending(path: "example-worker").path
		let sdk: [String: Any] = ["turnOrigin": "sdk", "promptSource": "sdk", "entrypoint": "sdk-cli", "cwd": cache]
		let trigger = ["kind": "task-notification", "subkind": "scheduled-trigger"]
		let cases: [(String, [String: Any], Bool)] = [
			("scheduled", ["turnOrigin": "scheduled", "promptSource": "system"], true),
			("trigger", ["origin": trigger], true),
			("worker", sdk, true),
			("desktop-worker", sdk.merging(["entrypoint": "claude-desktop"]) { $1 }, true),
			("human", sdk.merging(["origin": ["kind": "human"]]) { $1 }, false),
			("interactive", sdk.merging(["turnOrigin": "human"]) { $1 }, false),
			("old", ["promptSource": "sdk", "entrypoint": "sdk-cli", "cwd": cache], false),
			("named-client", sdk.merging(["entrypoint": "t3-code"]) { $1 }, false),
			("quadnode", sdk.merging(["entrypoint": "quadnode"]) { $1 }, false),
			("desktop-client", sdk.merging(["clientPlatform": "desktop_app"]) { $1 }, false),
			("project", sdk.merging(["cwd": "/work/project"]) { $1 }, false),
			("sibling", sdk.merging(["cwd": URL.cachesDirectory.path + "-backup/work"]) { $1 }, false),
			("fork", ["turnOrigin": "scheduled", "sessionId": "parent-session"], false)
		]
		for (id, fields, _) in cases {
			let start = prompt(id, fields)
			try fake.writeTranscript(id, lines: [start, prompt(id, ["turnOrigin": "scheduled"])])
		}
		let sessions = try await fake.store.sessions()
		#expect(sessions.count == cases.count)
		for (id, _, expected) in cases {
			#expect(sessions.first { $0.id == id }?.isAutomation == expected, "\(id)")
		}
	}

	@Test func ignoresInjectedAndSidechainMessagesBeforeFirstPrompt() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		try fake.writeTranscript("s", lines: [
			prompt("s", ["isMeta": true, "turnOrigin": "human"]),
			prompt("s", ["isSidechain": true, "turnOrigin": "human"]),
			prompt("s", ["turnOrigin": "scheduled"])
		])
		#expect(try await fake.store.sessions().first?.isAutomation == true)
	}

	@Test func partialHistoryCannotEstablishAnAutomatedStart() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		try fake.writeTranscript("s", lines: [
			TranscriptBuilder.compactBoundary("boundary", logicalParent: "older"),
			prompt("s", ["turnOrigin": "scheduled"])
		])
		#expect(try await fake.store.sessions().first?.isAutomation == false)
	}

	private func prompt(_ id: String, _ fields: [String: Any]) -> String {
		let base: [String: Any] = ["sessionId": id, "message": ["role": "user", "content": "<scheduled-task>"]]
		return TranscriptBuilder.chained("user", UUID().uuidString, parent: nil, base.merging(fields) { $1 })
	}
}
