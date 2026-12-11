import Foundation
import Testing
import QuadModels

/// The allow that answers an AskUserQuestion request: the input plus `answers` keyed by question text (verified live
/// against the CLI, docs/protocol.md §2).
struct AskUserQuestionReplyTests {
	static let input = JSONValue.object([
		"questions": .array([
			.object(["question": .string("Which fruits?"), "header": .string("Fruit"), "multiSelect": .bool(true), "options": .array([.object(["label": .string("Apple")]), .object(["label": .string("Banana")]), .object(["label": .string("Cherry")])])]),
			.object(["question": .string("Which size?"), "options": .array([.object(["label": .string("Small")]), .object(["label": .string("Large")])])]),
		]),
	])

	@Test func addsTheAnswersToTheOriginalInput() throws {
		let updated = AskUserQuestion.answeredInput(Self.input, answers: ["Which fruits?": "Apple, Cherry", "Which size?": "Large"])
		#expect(updated["questions"] == Self.input["questions"])
		#expect(updated["answers"] == .object(["Which fruits?": .string("Apple, Cherry"), "Which size?": .string("Large")]))
		let data = try JSONEncoder().encode(PermissionDecision.allow(updatedInput: updated))
		let json = try JSONDecoder().decode(JSONValue.self, from: data)
		#expect(json["behavior"] == .string("allow"))
		#expect(json["updatedInput"]?["answers"]?["Which size?"] == .string("Large"))
	}

	@Test func answerTextJoinsChosenLabelsInOptionOrderThenTypedText() throws {
		let ask = try #require(AskUserQuestion(toolName: "AskUserQuestion", input: Self.input))
		let fruits = ask.questions[0]
		#expect(fruits.answerText(chosen: ["Cherry", "Apple"], other: "") == "Apple, Cherry")
		#expect(fruits.answerText(chosen: ["Banana"], other: "  Kiwi ") == "Banana, Kiwi")
		#expect(fruits.answerText(chosen: [], other: " ") == nil)
		#expect(ask.questions[1].answerText(chosen: [], other: "Medium") == "Medium")
	}

	@Test func answerPromptIsOneCLIStyleLinePerQuestionInOrder() throws {
		let ask = try #require(AskUserQuestion(toolName: "AskUserQuestion", input: Self.input))
		#expect(ask.answerPrompt(["Which size?": "Large", "Which fruits?": "Apple, Cherry"]) == "My answers to your questions:\n\"Which fruits?\"=\"Apple, Cherry\"\n\"Which size?\"=\"Large\"")
		let single = try #require(AskUserQuestion(toolName: "AskUserQuestion", input: .object(["questions": .array([.object(["question": .string("Ship it?"), "options": .array([.object(["label": .string("Yes")])])])])])))
		#expect(single.answerPrompt(["Ship it?": "Not yet"]) == "My answer to your question:\n\"Ship it?\"=\"Not yet\"")
	}
}
