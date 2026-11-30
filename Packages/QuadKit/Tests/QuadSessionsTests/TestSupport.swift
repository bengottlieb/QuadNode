import Foundation
@testable import QuadSessions

/// A throwaway `~/.claude` lookalike with `projects/` and `sessions/`.
struct FakeClaudeDirectory {
	let root: URL

	init() throws {
		root = FileManager.default.temporaryDirectory.appending(path: "QuadSessionsTests-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: root.appending(path: "projects"), withIntermediateDirectories: true)
		try FileManager.default.createDirectory(at: root.appending(path: "sessions"), withIntermediateDirectories: true)
	}

	var store: LocalSessionStore { LocalSessionStore(claudeDirectory: root) }

	@discardableResult
	func writeTranscript(_ id: String, folder: String = "-Users-me-my-project", lines: [String], modified: Date? = nil) throws -> URL {
		let directory = root.appending(path: "projects/\(folder)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		let url = directory.appending(path: "\(id).jsonl")
		try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: url)
		if let modified { try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path) }
		return url
	}

	func writeLiveRecord(pid: Int32, sessionId: String) throws {
		let json = #"{"pid":\#(pid),"sessionId":"\#(sessionId)","cwd":"/Users/me/my.project","status":"busy","kind":"interactive","updatedAt":1796040074789}"#
		try Data(json.utf8).write(to: root.appending(path: "sessions/\(pid).json"))
	}

	func remove() { try? FileManager.default.removeItem(at: root) }
}

/// Collects a stream's elements so a test can wait for them while it keeps writing.
actor Collector<Element: Sendable> {
	private(set) var items: [Element] = []
	func add(_ item: Element) { items.append(item) }
}

struct TimedOut: Error {}

/// Polls `condition` every 50ms until it holds or `seconds` pass.
func waitUntil(_ seconds: Double = 5, _ condition: @Sendable () async -> Bool) async throws {
	let deadline = ContinuousClock.now + .seconds(seconds)
	while !(await condition()) {
		guard ContinuousClock.now < deadline else { throw TimedOut() }
		try await Task.sleep(for: .milliseconds(50))
	}
}

func append(_ text: String, to url: URL) throws {
	let handle = try FileHandle(forWritingTo: url)
	defer { try? handle.close() }
	try handle.seekToEnd()
	try handle.write(contentsOf: Data(text.utf8))
}
