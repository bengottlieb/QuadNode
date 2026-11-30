import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct TailAndWatchTests {
	typealias B = TranscriptBuilder

	@Test func tailYieldsAppendedEntriesBufferingPartialLines() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: [B.user("old", parent: nil, "already there")])
		let summary = SessionSummary(id: "s", fileURL: url, modified: Date())
		let collector = Collector<String>()
		// Subscribe here, not inside the task: `tail` records its start offset when called, and the task may not run before the first append.
		let entries = fake.store.tail(summary)
		let task = Task {
			for try await entry in entries { await collector.add(entry.envelope?.uuid ?? entry.type) }
		}
		defer { task.cancel() }

		let second = B.user("u2", parent: "u1", "second")
		try append(B.user("u1", parent: "old", "first") + "\n" + second.prefix(30), to: url)
		try await waitUntil { await collector.items == ["u1"] }
		try await Task.sleep(for: .milliseconds(400))
		#expect(await collector.items == ["u1"], "the partial line must wait for its newline")
		try append(second.dropFirst(30) + "\n", to: url)
		try await waitUntil { await collector.items == ["u1", "u2"] }

		try Data((B.user("r1", parent: nil, "after truncation") + "\n").utf8).write(to: url)
		try await waitUntil { await collector.items == ["u1", "u2", "r1"] }
	}

	@Test func tailReadsWithinOneCallAcrossTruncation() throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: [B.user("a", parent: nil, "a"), B.user("b", parent: "a", "b")])
		var tail = TranscriptTail(url: url, fromStart: true)
		#expect(try tail.read().count == 2)
		let handle = try FileHandle(forWritingTo: url)
		try handle.truncate(atOffset: 0)
		try handle.write(contentsOf: Data((B.user("c", parent: nil, "c") + "\n").utf8))
		try handle.close()
		#expect(try tail.read().compactMap(\.envelope?.uuid) == ["c"])
		try FileManager.default.removeItem(at: url)
		#expect(try tail.read().isEmpty)
	}

	@Test func tailFinishesWhenCancelled() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: [])
		let task = Task {
			for try await _ in fake.store.tail(SessionSummary(id: "s", fileURL: url, modified: Date())) {}
			return true
		}
		task.cancel()
		#expect(try await task.value)
	}

	@Test func changesFireForTranscriptsAndLiveRecords() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let collector = Collector<Int>()
		let task = Task {
			for await _ in fake.store.changes() { await collector.add(1) }
		}
		defer { task.cancel() }
		try await Task.sleep(for: .milliseconds(300))
		try fake.writeTranscript("new", lines: [B.user("u1", parent: nil, "hi")])
		try await waitUntil { await collector.items.count >= 1 }
		let before = await collector.items.count
		try await Task.sleep(for: .seconds(1))
		try fake.writeLiveRecord(pid: 1, sessionId: "new")
		try await waitUntil { await collector.items.count > before }
	}

	@Test(.enabled(if: FileManager.default.fileExists(atPath: LocalSessionStore().projectsDirectory.path)))
	func listsRealSessionsQuickly() async throws {
		let clock = ContinuousClock()
		var sessions: [SessionSummary] = []
		let elapsed = try await clock.measure { sessions = try await LocalSessionStore().sessions() }
		print("Listed \(sessions.count) real sessions in \(elapsed); \(sessions.filter(\.isReadOnly).count) live, \(sessions.filter { $0.cwd == nil }.count) without cwd")
		#expect(elapsed < .seconds(2))
		#expect(!sessions.isEmpty)
		#expect(sessions.map(\.modified) == sessions.map(\.modified).sorted(by: >))
	}
}
