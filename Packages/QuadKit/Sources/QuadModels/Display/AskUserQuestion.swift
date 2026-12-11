import Foundation

/// The agent's multiple-choice questions to the user: an `AskUserQuestion` tool call (docs/protocol.md §1,
/// "AskUserQuestion"). Usually 1–4 questions of 2–4 options each; the user may also type an answer of their own.
public struct AskUserQuestion: Sendable, Hashable {
	public static let toolName = "AskUserQuestion"

	public let questions: [Question]

	public struct Question: Sendable, Hashable {
		/// The full question; also the key of its answer.
		public let question: String
		/// The short chip shown with the question; nil when absent or empty.
		public let header: String?
		public let options: [Option]
		/// Several options may be chosen; otherwise one.
		public let multiSelect: Bool
	}

	public struct Option: Sendable, Hashable {
		public let label: String
		public let description: String?
		/// A mockup or snippet shown for the option.
		public let preview: String?
	}

	/// Nil unless `toolName` is AskUserQuestion and its input has at least one question with text. Missing headers,
	/// descriptions and previews are nil, a missing `multiSelect` is false, and options without a label are left out.
	public init?(toolName: String, input: JSONValue) {
		guard toolName == Self.toolName else { return nil }
		questions = (input["questions"]?.arrayValue ?? []).compactMap(Question.init(json:))
		guard !questions.isEmpty else { return nil }
	}

	static func trimmed(_ value: JSONValue?) -> String? {
		let text = value?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
		return text?.isEmpty == false ? text : nil
	}
}

extension AskUserQuestion.Question {
	init?(json: JSONValue) {
		guard let question = json["question"]?.stringValue, AskUserQuestion.trimmed(json["question"]) != nil else { return nil }
		self.question = question
		header = AskUserQuestion.trimmed(json["header"])
		options = (json["options"]?.arrayValue ?? []).compactMap(AskUserQuestion.Option.init(json:))
		multiSelect = json["multiSelect"]?.boolValue ?? false
	}
}

extension AskUserQuestion.Option {
	init?(json: JSONValue) {
		guard let label = AskUserQuestion.trimmed(json["label"]) else { return nil }
		self.label = label
		description = AskUserQuestion.trimmed(json["description"])
		preview = json["preview"]?.stringValue.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
	}
}
