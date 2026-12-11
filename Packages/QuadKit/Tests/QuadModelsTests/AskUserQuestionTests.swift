import Foundation
import Testing
@testable import QuadModels

/// `AskUserQuestion` calls and their answers as the CLI writes them (synthesized fixture): unanswered, answered with one
/// choice, with several (an array), and a call with missing fields answered in the result text only.
struct AskUserQuestionTests {
	static func calls() throws -> (uses: [String: ToolUse], results: [String: ToolResult]) {
		let items = Transcript(sessionId: "s", entries: try Fixtures.transcript("transcript-ask-user-question-synthesized")).items
		var uses: [String: ToolUse] = [:]
		var results: [String: ToolResult] = [:]
		for item in items {
			if case .toolUse(let use) = item.kind { uses[use.id] = use }
			if case .toolResult(let result) = item.kind { results[result.toolUseId] = result }
		}
		return (uses, results)
	}

	static func ask(_ id: String) throws -> AskUserQuestion {
		let use = try #require(try calls().uses[id])
		return try #require(AskUserQuestion(toolName: use.name, input: use.input))
	}

	@Test func readsQuestionsHeadersOptionsAndPreviews() throws {
		let question = try #require(try Self.ask("toolu_q1").questions.first)
		#expect(question.question == "Which store should the cache use?")
		#expect(question.header == "Storage")
		#expect(!question.multiSelect)
		#expect(question.options.map(\.label) == ["SQLite (Recommended)", "Plain files"])
		#expect(question.options[0].description == "One file, indexed lookups.")
		#expect(question.options[0].preview == nil)
		#expect(question.options[1].preview == "cache/\n  index.json\n  entries/")
		#expect(try Self.ask("toolu_q2").questions.map(\.multiSelect) == [true, false])
	}

	@Test func missingFieldsAreToleratedAndEmptyQuestionsDropped() throws {
		let ask = try Self.ask("toolu_q3")
		#expect(ask.questions.count == 1, "a question without text is left out")
		let question = try #require(ask.questions.first)
		#expect(question.header == nil)
		#expect(!question.multiSelect)
		#expect(question.options.map(\.label) == ["No"], "an option without a label is left out")
		#expect(question.options[0].description == nil)
		#expect(AskUserQuestion(toolName: "AskUserQuestion", input: .object([:])) == nil)
		#expect(AskUserQuestion(toolName: "Bash", input: try Self.calls().uses["toolu_q1"]!.input) == nil)
	}

	@Test func anUnansweredCallHasNoResult() throws {
		#expect(try Self.calls().results["toolu_q4"] == nil)
		#expect(try Self.ask("toolu_q4").questions.first?.multiSelect == true)
	}

	@Test func readsASingleChoiceFromTheStructuredResult() throws {
		let result = try #require(try Self.calls().results["toolu_q1"])
		#expect(try Self.ask("toolu_q1").answers(from: result) == [AskUserQuestion.Answer(labels: ["SQLite (Recommended)"])])
	}

	@Test func readsSeveralChoicesFromAnArray() throws {
		let result = try #require(try Self.calls().results["toolu_q2"])
		#expect(try Self.ask("toolu_q2").answers(from: result) == [AskUserQuestion.Answer(labels: ["macOS", "iOS"]), AskUserQuestion.Answer(labels: ["Yes"])])
	}

	@Test func fallsBackToTheResultTextAndKeepsTheUsersOwnAnswer() throws {
		let result = try #require(try Self.calls().results["toolu_q3"])
		#expect(try Self.ask("toolu_q3").answers(from: result) == [AskUserQuestion.Answer(labels: [], other: "Add a dark mode, please")])
	}

	@Test func readsSeveralAnswersFromTheResultText() throws {
		let ask = try Self.ask("toolu_q2")
		let plain = try #require(try Self.calls().results["toolu_q2"])
		let result = ToolResult(toolUseId: plain.toolUseId, isError: false, text: plain.text)
		#expect(ask.answers(from: result) == [AskUserQuestion.Answer(labels: ["macOS", "iOS"]), AskUserQuestion.Answer(labels: ["Yes"])])
		let joined = ToolResult(toolUseId: "t", isError: false, text: #"Your questions have been answered: "Ship a beta?"="No", "Which platforms ship first?"="iPadOS, Watch, too". You can now continue."#)
		#expect(ask.answers(from: joined) == [AskUserQuestion.Answer(labels: ["iPadOS"], other: "Watch, too"), AskUserQuestion.Answer(labels: ["No"])])
	}

	@Test func aDeniedCallHasNoAnswers() throws {
		let denied = ToolResult(toolUseId: "toolu_q1", isError: true, text: "The user doesn't want to proceed with this tool use.")
		#expect(try Self.ask("toolu_q1").answers(from: denied) == [nil])
	}
}
