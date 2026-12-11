import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// Only the newest unanswered main-agent question can be answered by a prompt; answered and older ones stay read-only.
struct QuestionPlacementTests {
	static let input: JSONValue = ["questions": [["question": "Which store?", "options": [["label": "SQLite"], ["label": "Files"]]]]]

	static func question(_ id: String, answered: Bool = false, sidechain: Bool = false) -> TranscriptRow {
		let result = answered ? ToolResult(toolUseId: id, isError: false, text: "answered") : nil
		return TranscriptRow(id: id, kind: .tool(ToolCall(id: id, name: "AskUserQuestion", input: input, result: result)), isSidechain: sidechain)
	}

	static func answerable(_ rows: [TranscriptRow]) -> String? {
		QuestionPlacement.answerableID(TranscriptDisplayItem.items(rows, mode: .full))
	}

	@Test func theNewestUnansweredQuestionIsAnswerable() {
		let start = TranscriptRow(id: "p1", kind: .user("Set up the cache"))
		#expect(Self.answerable([start, Self.question("q1")]) == "q1")
		#expect(Self.answerable([start, Self.question("q1"), TranscriptRow(id: "a1", kind: .assistant("Waiting.", isStreaming: false))]) == "q1")
		#expect(Self.answerable([start, Self.question("q1"), Self.question("q2")]) == "q2")
	}

	@Test func answeredOlderOrFollowedQuestionsAreNot() {
		let start = TranscriptRow(id: "p1", kind: .user("Set up the cache"))
		#expect(Self.answerable([start, Self.question("q1", answered: true)]) == nil)
		#expect(Self.answerable([start, Self.question("q1"), Self.question("q2", answered: true)]) == nil, "a newer answered one closes it")
		#expect(Self.answerable([Self.question("q1"), TranscriptRow(id: "p2", kind: .user("Use SQLite"))]) == nil)
		#expect(Self.answerable([Self.question("q1"), TranscriptRow(id: "p2", kind: .queuedPrompt("Use SQLite"))]) == nil)
		#expect(Self.answerable([start, Self.question("q1", sidechain: true)]) == nil, "a subagent's question")
	}
}
