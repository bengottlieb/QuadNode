import Foundation
import QuadModels
@testable import QuadSessions
import Testing

/// A Codex session's history as feed lines (docs/protocol.md §6).
struct CodexTranscriptLineTests {
	static func entry(_ turn: String, _ item: String, _ type: String = "agentMessage", text: String, started: Double? = 1_000, completed: Double? = 2_000) -> JSONValue {
		let item: JSONValue = type == "userMessage"
			? .object(["type": .string(type), "id": .string(item), "content": .array([.object(["type": .string("text"), "text": .string(text)])])])
			: .object(["type": .string(type), "id": .string(item), "text": .string(text)])
		return CodexTranscriptLine.entry(item: item, turnID: turn, startedAtMs: started, completedAtMs: completed)
	}

	static func line(_ entry: JSONValue) -> Data { CodexTranscriptLine.encoded(entry)! }

	@Test func entryRoundTripsAsOneSortedLine() throws {
		let entry = Self.entry("t1", "a", text: "Done / ok")
		let line = Self.line(entry)
		#expect(!line.contains(0x0a))
		#expect(String(decoding: line, as: UTF8.self) == #"{"completedAtMs":2000,"item":{"id":"a","text":"Done / ok","type":"agentMessage"},"startedAtMs":1000,"turnId":"t1","type":"codex-item"}"#)
		#expect(try JSONDecoder().decode(JSONValue.self, from: line) == entry)
		#expect(CodexTranscriptLine.key(of: entry) == "t1/a")
		let items = CodexTranscriptLine.items(fromLines: [line])
		#expect(items.map(\.id) == ["t1/a"])
		#expect(items.first?.date == Date(timeIntervalSince1970: 1))
		#expect(CodexTranscriptLine.entry(item: .object(["id": .string("x")]), turnID: "t", startedAtMs: nil, completedAtMs: nil)["startedAtMs"] == nil)
	}

	/// The last line for an item wins, at the position of its first line; garbled and foreign lines are skipped.
	@Test func lastLineWinsAtItsFirstPosition() {
		let lines = [
			Self.line(Self.entry("t1", "u", "userMessage", text: "Question")),
			Self.line(Self.entry("t1", "a", text: "Working")),
			Data("not json".utf8),
			Data(#"{"type":"user","uuid":"x"}"#.utf8),
			Self.line(Self.entry("t1", "b", text: "Second")),
			Self.line(Self.entry("t1", "a", text: "Finished")),
		]
		let items = CodexTranscriptLine.items(fromLines: lines)
		#expect(items.map(\.kind) == [.userText("Question"), .assistantText("Finished"), .assistantText("Second")])
		#expect(CodexTranscriptLine.entries(fromLines: lines).count == 3)
	}
}
