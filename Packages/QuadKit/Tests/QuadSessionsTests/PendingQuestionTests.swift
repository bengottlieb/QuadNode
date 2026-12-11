import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// An unanswered `AskUserQuestion` call is the session's pending ask, like a desktop-app wrap_up (synthesized lines).
struct PendingQuestionTests {
	typealias B = TranscriptBuilder

	static func question(_ uuid: String, parent: String?, text: String = "  Which store should the cache use? ", sidechain: Bool = false) -> String {
		let input: [String: Any] = ["questions": [["question": text, "header": "Storage", "multiSelect": false, "options": [["label": "SQLite", "description": "One file."], ["label": "Plain files", "description": "JSON per entry."]]]]]
		let block: [String: Any] = ["type": "tool_use", "id": "toolu_\(uuid)", "name": "AskUserQuestion", "input": input]
		return B.chained("assistant", uuid, parent: parent, ["message": ["id": "msg_\(uuid)", "role": "assistant", "content": [block]], "isSidechain": sidechain])
	}

	static func answer(_ uuid: String, parent: String, question: String) -> String {
		let block: [String: Any] = ["type": "tool_result", "tool_use_id": "toolu_\(question)", "content": #"Your questions have been answered: "Which store should the cache use?"="SQLite"."#]
		return B.chained("user", uuid, parent: parent, ["message": ["role": "user", "content": [block]], "toolUseResult": ["answers": ["Which store should the cache use?": "SQLite"]]])
	}

	static let start = [B.user("u1", parent: nil, "Set up the cache"), B.assistant("a1", parent: "u1", id: "m1", "Looking at the options.")]

	func scan(_ lines: [String]) -> String? {
		TranscriptScanner.PendingAsk.find(in: lines.map { Data($0.utf8) })
	}

	@Test func anUnansweredQuestionIsTheAsk() {
		#expect(scan(Self.start + [Self.question("q1", parent: "a1")]) == "Which store should the cache use?")
		#expect(scan(Self.start + [Self.question("q1", parent: "a1"), B.metadata("tools-used", ["tools": ["AskUserQuestion"]])]) == "Which store should the cache use?")
	}

	@Test func itsToolResultAnswersIt() {
		#expect(scan(Self.start + [Self.question("q1", parent: "a1"), Self.answer("r1", parent: "q1", question: "q1"), B.assistant("a2", parent: "r1", id: "m3", "Using SQLite.")]) == nil)
		#expect(scan(Self.start + [Self.question("q1", parent: "a1"), B.toolResult("r1", parent: "q1", tool: "toolu_other")]) == "Which store should the cache use?", "another call's result doesn't")
	}

	@Test func aTypedPromptAnswersIt() {
		#expect(scan(Self.start + [Self.question("q1", parent: "a1"), B.user("u2", parent: "q1", "Use SQLite")]) == nil)
	}

	@Test func theNewestAskDecides() {
		let answered = Self.start + [Self.question("q1", parent: "a1"), Self.answer("r1", parent: "q1", question: "q1")]
		#expect(scan(answered + [PendingAskTests.wrapUp("w1", ask: "Push?")]) == "Push?")
		#expect(scan(PendingAskTests.turnEnd(ask: "Push?") + [Self.question("q2", parent: "a1", text: "Which branch?")]) == "Which branch?")
		#expect(scan(Self.start + [Self.question("q1", parent: "a1"), Self.question("q9", parent: "q1", text: "Sub-agent?", sidechain: true)]) == "Which store should the cache use?")
	}
}
