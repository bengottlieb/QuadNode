import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// What a hosted session's question card sends: one answer per question, single choice exclusive, multiple choice toggled.
struct QuestionChoicesTests {
	static let ask = AskUserQuestion(toolName: "AskUserQuestion", input: .object(["questions": .array([
		.object(["question": .string("Which size?"), "options": .array([.object(["label": .string("Small")]), .object(["label": .string("Large")])])]),
		.object(["question": .string("Which fruits?"), "multiSelect": .bool(true), "options": .array([.object(["label": .string("Apple")]), .object(["label": .string("Banana")])])]),
	])]))!

	@Test func answersOnlyOnceEveryQuestionHasOne() {
		var choices = QuestionChoices()
		choices.pick("Small", question: 0, isMultiple: false)
		#expect(choices.answers(to: Self.ask) == nil)
		choices.pick("Banana", question: 1, isMultiple: true)
		choices.pick("Apple", question: 1, isMultiple: true)
		#expect(choices.answers(to: Self.ask) == ["Which size?": "Small", "Which fruits?": "Apple, Banana"])
		choices.pick("Banana", question: 1, isMultiple: true)
		#expect(choices.answers(to: Self.ask)?["Which fruits?"] == "Apple", "a second pick unticks")
	}

	@Test func singleChoiceIsAnOptionOrTypedTextNeverBoth() {
		var choices = QuestionChoices()
		choices.pick("Small", question: 0, isMultiple: false)
		choices.type("Medium", question: 0, isMultiple: false)
		#expect(choices.chosen[0] == nil)
		choices.pick("Apple", question: 1, isMultiple: true)
		#expect(choices.answers(to: Self.ask)?["Which size?"] == "Medium")
		choices.pick("Large", question: 0, isMultiple: false)
		#expect(choices.typed[0] == nil)
		#expect(choices.answers(to: Self.ask)?["Which size?"] == "Large")
	}
}
