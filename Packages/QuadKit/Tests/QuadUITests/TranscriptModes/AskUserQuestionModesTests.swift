import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// An `AskUserQuestion` call is a question to the user: its own card in Compact and Messages, never folded into a tool group.
struct AskUserQuestionModesTests {
	static let input: JSONValue = ["questions": [["question": "Which store?", "header": "Storage", "options": [["label": "SQLite"], ["label": "Files"]]]]]

	static func rows() -> [TranscriptRow] {
		[
			TranscriptRow(id: "p1", kind: .user("Set up the cache")),
			TranscriptRow(id: "b1", kind: .tool(ToolCall(id: "b1", name: "Bash", input: ["command": "ls"]))),
			TranscriptRow(id: "q1", kind: .tool(ToolCall(id: "q1", name: "AskUserQuestion", input: input))),
			TranscriptRow(id: "b2", kind: .tool(ToolCall(id: "b2", name: "Bash", input: ["command": "make"]))),
			TranscriptRow(id: "a1", kind: .assistant("Done.", isStreaming: false)),
		]
	}

	@Test func compactKeepsTheQuestionOutOfTheToolGroups() {
		#expect(WrapUpPlacementTests.ids(TranscriptDisplayItem.items(Self.rows(), mode: .compact)) == ["p1", "tools[b1]", "q1", "tools[b2]", "a1"])
	}

	@Test func messagesShowsTheQuestion() {
		#expect(WrapUpPlacementTests.ids(TranscriptDisplayItem.items(Self.rows(), mode: .messages)) == ["p1", "q1", "a1"])
	}
}
