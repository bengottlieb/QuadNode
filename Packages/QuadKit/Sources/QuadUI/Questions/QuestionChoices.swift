import Foundation
import QuadModels

/// What the user has chosen and typed on a hosted session's question card, per question (by index). A single-choice
/// question holds one option or the user's own text, never both; a multiple-choice one any options plus text.
struct QuestionChoices: Equatable {
	private(set) var chosen: [Int: Set<String>] = [:]
	private(set) var typed: [Int: String] = [:]

	/// Picks an option: toggles it for multiple choice, otherwise replaces the choice (and any typed text).
	mutating func pick(_ label: String, question index: Int, isMultiple: Bool) {
		if isMultiple {
			chosen[index, default: []].formSymmetricDifference([label])
		} else {
			chosen[index] = [label]
			typed[index] = nil
		}
	}

	/// The user's own answer; for single choice, typing something clears the chosen option.
	mutating func type(_ text: String, question index: Int, isMultiple: Bool) {
		typed[index] = text
		if !isMultiple, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { chosen[index] = nil }
	}

	/// Nothing chosen or typed yet.
	var isEmpty: Bool {
		chosen.values.allSatisfy(\.isEmpty) && typed.values.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
	}

	/// The `answers` to send, keyed by question text (`AskUserQuestion.Question.answerText`); nil until every question has one.
	func answers(to ask: AskUserQuestion) -> [String: String]? {
		var answers: [String: String] = [:]
		for (index, question) in ask.questions.enumerated() {
			guard let text = question.answerText(chosen: chosen[index] ?? [], other: typed[index] ?? "") else { return nil }
			answers[question.question] = text
		}
		return answers
	}
}
