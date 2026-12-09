import Foundation
import QuadModels
@testable import QuadSessions
import Testing
@testable import QuadLink
@testable import QuadUI

/// Codex sessions followed from another Mac (docs/protocol.md §6): the owner serves a feed file only to a follower that
/// reads the format, and the follower shows the mirror's lines, a later line replacing an earlier one.
@MainActor struct CodexFollowTests {
	nonisolated static func entry(_ item: String, _ text: String, type: String = "agentMessage") -> JSONValue {
		let body: JSONValue = type == "userMessage"
			? .object(["type": .string(type), "id": .string(item), "content": .array([.object(["type": .string("text"), "text": .string(text)])])])
			: .object(["type": .string(type), "id": .string(item), "text": .string(text)])
		return CodexTranscriptLine.entry(item: body, turnID: "t1", startedAtMs: 1_000, completedAtMs: nil)
	}

	nonisolated static func line(_ item: String, _ text: String, type: String = "agentMessage") -> Data {
		CodexTranscriptLine.encoded(entry(item, text, type: type))!
	}

	private struct History: CodexHistoryReading {
		let summaries: [SessionSummary]
		func sessions() async throws -> [SessionSummary] { summaries }
		func entries(for rawID: String) async throws -> [JSONValue] {
			[CodexFollowTests.entry("u", "Question", type: "userMessage"), CodexFollowTests.entry("a", "Answer")]
		}
	}

	#if os(macOS)
		@Test func ownerServesPublishedCodexSessionsOnlyToFollowersThatReadThem() async throws {
			let directory = FileManager.default.temporaryDirectory.appending(path: "CodexFollowTests-\(UUID().uuidString)")
			defer { try? FileManager.default.removeItem(at: directory) }
			let session = SessionSummary(codexID: "thread-1", title: "Codex work", modified: .now)
			let workspace = Workspace(store: DemoSessionStore(), codexHistory: History(summaries: [session]), projects: DemoFixtures.projects)
			workspace.checksGuard = false
			await workspace.refreshCodexHistory()
			#expect(workspace.followableTranscript(session.id, formats: ["codex"]) == nil)

			workspace.enableCodexFeeds(nodeDirectory: directory)
			#expect(workspace.followableTranscript(session.id) == nil)
			#expect(workspace.followableTranscript("codex:unknown", formats: ["codex"]) == nil)
			let url = try #require(workspace.followableTranscript(session.id, formats: ["codex"]))
			#expect(url == directory.appending(path: "CodexFeeds/thread-1.jsonl"))
			await workspace.codexFeeds?.refreshes["thread-1"]?.value
			let lines = try Data(contentsOf: url).split(separator: 0x0a).map { Data($0) }
			#expect(CodexTranscriptLine.items(fromLines: lines).map(\.kind) == [.userText("Question"), .assistantText("Answer")])

			workspace.toggleHidden(session)
			#expect(workspace.followableTranscript(session.id, formats: ["codex"]) == nil)
		}
	#endif

	@Test func followerShowsCodexLinesWithLaterLinesReplacingEarlierOnes() async throws {
		let directory = FileManager.default.temporaryDirectory.appending(path: "CodexFollowTests-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: directory) }
		let mirror = TranscriptMirror(directory: directory)
		let key = TranscriptFollowKey(nodeID: "studio", sessionID: "codex:thread-1")
		_ = mirror.append(TranscriptChunk(ownerNodeID: "studio", sessionID: key.sessionID, startLine: 2, firstLine: 2, lines: [Self.line("u", "Question", type: "userMessage"), Self.line("a", "Working")]), to: key)
		let link = NodeLink(nodeInfo: { NodeInfo(id: "here", name: "Here", appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), mirror: mirror)
		let remote = NodeSession(id: key.sessionID, rawID: "thread-1", provider: "codex", modified: .now, project: RemoteFixtures.app.id, phase: SessionPhase.inactive.rawValue)
		let session = try #require(RemoteSession.summaries(from: [RemoteFixtures.node("studio", sessions: [remote])]).first)
		let model = TranscriptModel(session: session, store: DemoSessionStore(), nodeLink: link)
		let task = Task { await model.load() }
		defer { task.cancel() }

		#expect(await RemoteFixtures.eventually { !model.isLoading && model.fold.items.contains { $0.kind == .assistant("Working", isStreaming: false) } })
		#expect(await RemoteFixtures.eventually { model.fold.items.first?.kind == .notice("Earlier history isn't loaded") })
		#expect(model.fold.items.contains { $0.kind == .user("Question") })
		guard case .savedCopy = model.remoteDisplay else { Issue.record("not a saved copy: \(model.remoteDisplay)"); return }

		// The reply finished: its new line replaces the earlier one rather than adding a row.
		link.receive(TranscriptChunk(ownerNodeID: "studio", sessionID: key.sessionID, startLine: 4, firstLine: 2, lines: [Self.line("a", "Done")]))
		#expect(await RemoteFixtures.eventually { model.fold.items.contains { $0.kind == .assistant("Done", isStreaming: false) } })
		#expect(!model.fold.items.contains { $0.kind == .assistant("Working", isStreaming: false) })
		#expect(model.fold.items.filter { if case .assistant = $0.kind { true } else { false } }.count == 1)
	}
}
