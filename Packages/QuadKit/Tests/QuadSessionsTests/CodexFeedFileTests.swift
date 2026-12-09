import Foundation
import QuadModels
@testable import QuadSessions
import Testing

#if os(macOS)
	/// The owner's Codex feed files: append-only, only what changed, resumed from an existing file.
	@MainActor struct CodexFeedFileTests {
		/// History the tests set, standing in for the app server.
		actor History: CodexHistoryReading {
			var current: [JSONValue] = []
			private(set) var reads = 0
			func set(_ entries: [JSONValue]) { current = entries }
			func sessions() -> [SessionSummary] { [] }
			func entries(for rawID: String) -> [JSONValue] {
				reads += 1
				return current
			}
		}

		let directory = FileManager.default.temporaryDirectory.appending(path: "CodexFeedFileTests-\(UUID().uuidString)")
		func entry(_ item: String, _ text: String) -> JSONValue { CodexTranscriptLineTests.entry("t1", item, text: text) }
		func lines(_ url: URL) throws -> [String] { try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init) }

		@Test func appendsOnlyChangesAndResumes() throws {
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			defer { try? FileManager.default.removeItem(at: directory) }
			let url = directory.appending(path: "feed.jsonl")
			var file = try CodexFeedFile(url: url)
			#expect(try file.append([entry("a", "One"), entry("b", "Two")]) == 2)
			#expect(try file.append([entry("a", "One"), entry("b", "Two")]) == 0)
			#expect(try file.append([entry("a", "One"), entry("b", "Two, done"), entry("c", "Three")]) == 2)
			#expect(try lines(url).count == 4)

			// Reopened (a relaunch) with a write cut short: the partial line goes, the rest counts as written.
			let handle = try FileHandle(forWritingTo: url)
			try handle.seekToEnd()
			try handle.write(contentsOf: Data(#"{"type":"codex-it"#.utf8))
			try handle.close()
			var reopened = try CodexFeedFile(url: url)
			#expect(try lines(url).count == 4)
			#expect(try reopened.append([entry("a", "One"), entry("b", "Two, done"), entry("c", "Three")]) == 0)
			#expect(try reopened.append([entry("a", "One"), entry("b", "Two, done"), entry("c", "Three"), entry("d", "Four")]) == 1)
			let items = CodexTranscriptLine.items(fromLines: try lines(url).map { Data($0.utf8) })
			#expect(items.map(\.kind) == [.assistantText("One"), .assistantText("Two, done"), .assistantText("Three"), .assistantText("Four")])
		}

		@Test func feedsRefreshFromHistoryWithoutOverlapping() async throws {
			defer { try? FileManager.default.removeItem(at: directory) }
			let history = History()
			await history.set([entry("a", "One")])
			let feeds = CodexFeeds(directory: directory, history: history)
			#expect(feeds.feed(for: "../escape") == nil)
			let url = try #require(feeds.feed(for: "thread-1"))
			#expect(url.lastPathComponent == "thread-1.jsonl" && FileManager.default.fileExists(atPath: url.path))
			#expect(feeds.feed(for: "thread-1") == url)
			await feeds.refreshes["thread-1"]?.value
			#expect(await history.reads == 1)
			#expect(try lines(url).count == 1)

			// Within the minimum interval a marker refreshes nothing.
			await history.set([entry("a", "One"), entry("b", "Two")])
			_ = feeds.feed(for: "thread-1")
			#expect(feeds.refreshes["thread-1"] == nil)
			#expect(try lines(url).count == 1)
		}

		@Test func pruneDeletesOnlyOldFeeds() throws {
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			defer { try? FileManager.default.removeItem(at: directory) }
			let old = directory.appending(path: "old.jsonl"), fresh = directory.appending(path: "fresh.jsonl")
			FileManager.default.createFile(atPath: old.path, contents: Data())
			FileManager.default.createFile(atPath: fresh.path, contents: Data())
			try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-CodexFeeds.retention - 60)], ofItemAtPath: old.path)
			CodexFeeds.prune(directory: directory)
			#expect(!FileManager.default.fileExists(atPath: old.path))
			#expect(FileManager.default.fileExists(atPath: fresh.path))
		}
	}
#endif
