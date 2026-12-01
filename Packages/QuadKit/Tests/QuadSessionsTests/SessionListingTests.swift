import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct SessionListingTests {
	typealias B = TranscriptBuilder

	@Test func listsSessionsWithMetadataNewestFirst() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let now = Date()
		try fake.writeTranscript("titled", lines: [B.metadata("queue-operation", ["operation": "enqueue"]), B.user("u1", parent: nil, "<command-name>/clear</command-name>"), B.user("u2", parent: "u1", "Fix the build"), B.customTitle("Old title"), B.agentName("Agent"), B.customTitle("Build fix"), B.lastPrompt("Fix the build", leaf: "u2")], modified: now)
		try fake.writeTranscript("named", lines: [B.at("2026-11-30T09:59:00.000Z", B.user("u1", parent: nil, "Hello")), B.agentName("Named agent")], modified: now - 60)
		let long = String(repeating: "word ", count: 40)
		try fake.writeTranscript("untitled", folder: "-other", lines: [B.user("m", parent: nil, "caveat", meta: true), B.at("2026-11-30T09:58:00.000Z", B.user("u1", parent: "m", "Line one\n" + long))], modified: now - 120)
		try fake.writeTranscript("agent-a1", folder: "-Users-me-my-project/titled/subagents", lines: [B.user("x", parent: nil, "sub")])

		let sessions = try await fake.store.sessions()
		#expect(sessions.map(\.id) == ["titled", "named", "untitled"])
		#expect(sessions[0].title == "Build fix")
		#expect(sessions[0].lastPrompt == "Fix the build")
		#expect(sessions[0].cwd == "/Users/me/my.project")
		#expect(sessions[1].title == "Named agent")
		let title = try #require(sessions[2].title)
		#expect(title.hasPrefix("Line one word word") && title.hasSuffix("…") && title.count == TranscriptScanner.titleLength)
		#expect(sessions.allSatisfy { !$0.isReadOnly })
	}

	@Test func titlePreviewPreservesLineBreaksAndCharacterBoundaries() {
		let family = "👨‍👩‍👧‍👦"
		let full = String(repeating: family, count: TranscriptScanner.titleLength)
		#expect(TranscriptScanner.truncated("  first\r\n\nsecond\n  ") == "first second")
		#expect(TranscriptScanner.truncated(full + "  \n") == full)
		#expect(TranscriptScanner.truncated(full + "more") == full.dropLast() + "…")
	}

	@Test func readsOnlyHeadAndTailOfLargeTranscripts() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let filler = (0..<2000).map { B.assistant("f\($0)", parent: $0 == 0 ? "u1" : "f\($0 - 1)", id: "m\($0)", String(repeating: "x", count: 500)) }
		let lines = [B.user("u1", parent: nil, "Start here"), B.customTitle("Early title")] + filler + [B.customTitle("Late title"), B.lastPrompt("Most recent", leaf: "f1999")]
		let url = try fake.writeTranscript("big", lines: lines)
		let size = try #require(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
		#expect(size > TranscriptScanner.tailSize * 2)
		let summary = try #require(try await fake.store.sessions().first)
		#expect(summary.title == "Late title")
		#expect(summary.lastPrompt == "Most recent")
		#expect(summary.cwd == B.cwd)
	}

	@Test func marksSessionsOwnedByLiveProcessesReadOnly() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		try fake.writeTranscript("live", lines: [B.user("u1", parent: nil, "a")])
		try fake.writeTranscript("stale", lines: [B.user("u1", parent: nil, "b")])
		try fake.writeLiveRecord(pid: ProcessInfo.processInfo.processIdentifier, sessionId: "live")
		try fake.writeLiveRecord(pid: 999_999, sessionId: "stale")
		try Data("not json".utf8).write(to: fake.root.appending(path: "sessions/123.abc.key"))

		let live = try await fake.store.liveSessions()
		#expect(live.map(\.sessionId) == ["live"])
		let sessions = try await fake.store.sessions()
		#expect(sessions.first { $0.id == "live" }?.isReadOnly == true)
		#expect(sessions.first { $0.id == "live" }?.owner?.status == "busy")
		#expect(sessions.first { $0.id == "stale" }?.isReadOnly == false)
	}

	@Test func refreshesChangedFilesAndDropsDeletedOnes() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("a", lines: [B.user("u1", parent: nil, "a"), B.customTitle("One")])
		try fake.writeTranscript("b", lines: [B.user("u1", parent: nil, "b")])
		#expect(try await fake.store.sessions().count == 2)
		let store = fake.store
		_ = try await store.sessions()
		try append(B.customTitle("Two") + "\n", to: url)
		try FileManager.default.removeItem(at: fake.root.appending(path: "projects/-Users-me-my-project/b.jsonl"))
		let sessions = try await store.sessions()
		#expect(sessions.map(\.title) == ["Two"])
	}

	@Test func readsAllEntriesInFileOrder() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		try fake.writeTranscript("s", lines: ActivePathTests.branched + ["{not json"])
		let summary = try #require(try await fake.store.sessions().first)
		let entries = try await fake.store.entries(for: summary)
		#expect(entries.count == ActivePathTests.branched.count)
		#expect(Transcript(sessionId: summary.id, entries: entries).summaryTexts.last == "done")
	}

	@Test func missingDirectoriesListNothing() async throws {
		let store = LocalSessionStore(claudeDirectory: URL(filePath: "/nonexistent-\(UUID().uuidString)"))
		#expect(try await store.sessions().isEmpty)
		#expect(try await store.liveSessions().isEmpty)
	}
}
