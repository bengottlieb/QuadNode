import Foundation
import Testing
@testable import QuadSessions

/// `LocalSessionStore.delete(_:)` against a throwaway `~/.claude` lookalike. Items go to a temporary "Trash" folder
/// instead of the real Trash.
struct SessionDeleteTests {
	typealias B = TranscriptBuilder

	private func store(_ fake: FakeClaudeDirectory, trash: URL) throws -> LocalSessionStore {
		try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
		var store = fake.store
		store.trash = { url in try FileManager.default.moveItem(at: url, to: trash.appending(path: url.lastPathComponent)) }
		return store
	}

	private func summary(_ id: String, _ url: URL) -> SessionSummary {
		SessionSummary(id: id, fileURL: url, modified: .now)
	}

	@Test func movesTheTranscriptAndItsFolderAndNothingElse() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let trash = fake.root.appending(path: "Trash")
		let store = try store(fake, trash: trash)
		let url = try fake.writeTranscript("gone", lines: [B.user("u1", parent: nil, "a")])
		let kept = try fake.writeTranscript("kept", lines: [B.user("u1", parent: nil, "b")])
		try fake.writeTranscript("agent-a1", folder: "-Users-me-my-project/gone/subagents", lines: [B.user("x", parent: nil, "sub")])
		try fake.writeTranscript("agent-a2", folder: "-Users-me-my-project/kept/subagents", lines: [B.user("x", parent: nil, "sub")])
		let folder = url.deletingLastPathComponent()

		try await store.delete(summary("gone", url))
		let manager = FileManager.default
		#expect(try manager.contentsOfDirectory(atPath: folder.path).sorted() == ["kept", "kept.jsonl"])
		#expect(try manager.contentsOfDirectory(atPath: trash.path).sorted() == ["gone", "gone.jsonl"])
		#expect(manager.fileExists(atPath: trash.appending(path: "gone/subagents/agent-a1.jsonl").path))
		#expect(manager.fileExists(atPath: kept.path))
		#expect(try await store.sessions().map(\.id) == ["kept"])
	}

	@Test func refusesWhileALiveProcessHasTheSession() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let store = try store(fake, trash: fake.root.appending(path: "Trash"))
		let url = try fake.writeTranscript("live", lines: [B.user("u1", parent: nil, "a")])
		try fake.writeLiveRecord(pid: ProcessInfo.processInfo.processIdentifier, sessionId: "live")
		await #expect(throws: SessionStoreError.self) { try await store.delete(summary("live", url)) }
		#expect(FileManager.default.fileExists(atPath: url.path))
	}

	@Test func refusesFilesOutsideAProjectFolder() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let store = try store(fake, trash: fake.root.appending(path: "Trash"))
		let outside = fake.root.appending(path: "elsewhere/x.jsonl")
		try FileManager.default.createDirectory(at: outside.deletingLastPathComponent(), withIntermediateDirectories: true)
		try Data("{}\n".utf8).write(to: outside)
		let topLevel = fake.root.appending(path: "projects/y.jsonl")
		try Data("{}\n".utf8).write(to: topLevel)
		let nested = try fake.writeTranscript("z", folder: "-p/z/subagents", lines: [B.user("u1", parent: nil, "a")])
		let real = try fake.writeTranscript("real", lines: [B.user("u1", parent: nil, "a")])

		for (id, url) in [("x", outside), ("y", topLevel), ("z", nested), ("other", real), ("missing", real.deletingLastPathComponent().appending(path: "missing.jsonl"))] {
			await #expect(throws: SessionStoreError.self) { try await store.delete(summary(id, url)) }
		}
		await #expect(throws: SessionStoreError.self) { try await store.delete(SessionSummary(codexID: "c", modified: .now)) }
		for url in [outside, topLevel, nested, real] {
			#expect(FileManager.default.fileExists(atPath: url.path))
		}
	}
}
