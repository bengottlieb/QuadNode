import Foundation

public extension AskUserQuestion {
	/// The `updatedInput` of the allow that answers the questions (docs/protocol.md §2, "Answering AskUserQuestion"):
	/// the request's input plus `answers`, an object keyed by each question's text with the answer text as its value.
	static func answeredInput(_ input: JSONValue, answers: [String: String]) -> JSONValue {
		var object = input.objectValue ?? [:]
		object["answers"] = .object(answers.mapValues(JSONValue.string))
		return .object(object)
	}
}

public extension AskUserQuestion.Question {
	/// The answer text the CLI is sent for a choice: the chosen labels in option order, then the user's own text, joined
	/// with ", ". Nil when nothing is chosen or typed.
	func answerText(chosen: Set<String>, other: String) -> String? {
		let typed = other.trimmingCharacters(in: .whitespacesAndNewlines)
		let parts = options.map(\.label).filter(chosen.contains) + (typed.isEmpty ? [] : [typed])
		return parts.isEmpty ? nil : parts.joined(separator: ", ")
	}
}

public extension AskUserQuestion {
	/// The answers as a prompt, one `"question"="answer"` line per question in question order after a short lead-in,
	/// phrased like the CLI's own tool_result. Used when this Mac takes the session over to answer (a session another app
	/// has open, here or on another Mac): the process that asked is then gone, and its pending tool call with it, so
	/// there's no tool_result left to send; the new process reads the answer as the user's next prompt.
	func answerPrompt(_ answers: [String: String]) -> String {
		let lines = questions.compactMap { question in answers[question.question].map { "\"\(question.question)\"=\"\($0)\"" } }
		let leadIn = lines.count == 1 ? "My answer to your question:" : "My answers to your questions:"
		return ([leadIn] + lines).joined(separator: "\n")
	}
}
