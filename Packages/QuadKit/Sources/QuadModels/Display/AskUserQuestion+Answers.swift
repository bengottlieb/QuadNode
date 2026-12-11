import Foundation

public extension AskUserQuestion {
	/// One question's answer: the options chosen, in option order, and what the user typed instead of (or besides) them.
	struct Answer: Sendable, Hashable {
		public let labels: [String]
		public let other: String?

		public init(labels: [String], other: String? = nil) {
			self.labels = labels
			self.other = other
		}
	}

	/// The answers a tool_result carries, one per question (nil when it has none for that question). The structured
	/// result's `answers` object leads (keyed by question text; a string, or an array of labels), else the result text's
	/// `"question"="answer"` pairs (docs/protocol.md §1, "AskUserQuestion").
	func answers(from result: ToolResult) -> [Answer?] {
		if let answers = result.structured?["answers"]?.objectValue {
			return questions.map { question in answers[question.question].flatMap(question.answer(from:)) }
		}
		let texts = Self.answerTexts(in: result.text, questions: questions.map(\.question))
		return questions.map { question in texts[question.question].flatMap(question.answer(to:)) }
	}

	/// Each question's answer in the result text: its marker `"question"="` up to the next question's marker (less the
	/// `", ` before it) or, for the last, up to the closing `". `.
	internal static func answerTexts(in text: String, questions: [String]) -> [String: String] {
		let starts = questions.compactMap { question in text.range(of: "\"\(question)\"=\"").map { (question, $0) } }.sorted { $0.1.lowerBound < $1.1.lowerBound }
		var texts: [String: String] = [:]
		for (index, (question, marker)) in starts.enumerated() {
			let end: String.Index
			if index + 1 < starts.count {
				end = text[marker.upperBound..<starts[index + 1].1.lowerBound].range(of: "\", ", options: .backwards)?.lowerBound ?? starts[index + 1].1.lowerBound
			} else {
				end = text[marker.upperBound...].range(of: "\". ", options: .backwards)?.lowerBound ?? text[marker.upperBound...].lastIndex(of: "\"") ?? text.endIndex
			}
			texts[question] = String(text[marker.upperBound..<end])
		}
		return texts
	}
}

public extension AskUserQuestion.Question {
	/// A structured answer: a string (see `answer(to:)`) or an array of labels; anything else is no answer.
	func answer(from value: JSONValue) -> AskUserQuestion.Answer? {
		if let text = value.stringValue { return answer(to: text) }
		guard let parts = value.arrayValue?.compactMap(\.stringValue) else { return nil }
		return answer(parts: parts)
	}

	/// An answer as text: one option's label, or for multiple choice labels joined with commas; what matches no label is
	/// the user's own text. Nil when empty.
	func answer(to text: String) -> AskUserQuestion.Answer? {
		let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return nil }
		if options.contains(where: { $0.label == trimmed }) || !multiSelect { return answer(parts: [trimmed]) }
		return answer(parts: trimmed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
	}

	private func answer(parts: [String]) -> AskUserQuestion.Answer? {
		let labels = options.map(\.label).filter(parts.contains)
		let other = parts.filter { part in !part.isEmpty && !labels.contains(part) }.joined(separator: ", ")
		guard !labels.isEmpty || !other.isEmpty else { return nil }
		return AskUserQuestion.Answer(labels: labels, other: other.isEmpty ? nil : other)
	}
}
