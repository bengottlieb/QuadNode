import SwiftUI
import QuadModels

/// An `AskUserQuestion` call in a transcript (any session: hosted, stored or on another Mac): each question with its
/// options, the chosen ones (and the user's own text) marked once the tool_result has come; until then it waits on the
/// user. The newest unanswered one (`answerableQuestionID`) of a session the screen gave a `questionRoute` (stored here,
/// or on another Mac) can be answered by taking the session over (`PromptAnswerQuestionCard`); a hosted session's open
/// question is answered on `AskUserQuestionApprovalCard` instead.
struct AskUserQuestionCard: View {
	/// The row id; nil where the card can't be answered (the remote control panel's copy).
	let id: String?
	let ask: AskUserQuestion
	/// Nil while the question waits for an answer.
	let result: ToolResult?
	@Environment(\.questionRoute) private var route
	@Environment(\.answerableQuestionID) private var answerableID

	var body: some View {
		if result == nil, let id, id == answerableID, let route {
			PromptAnswerQuestionCard(ask: ask, route: route(id))
		} else {
			QuestionResultCard(ask: ask, result: result)
		}
	}
}

/// The questions read-only: what was chosen once answered, else waiting.
struct QuestionResultCard: View {
	let ask: AskUserQuestion
	let result: ToolResult?

	var body: some View {
		let answers = result.map(ask.answers(from:)) ?? []
		VStack(alignment: .leading) {
			ForEach(Array(ask.questions.enumerated()), id: \.offset) { index, question in
				let answer = answers.indices.contains(index) ? answers[index] : nil
				QuestionSection(question: question, chosen: Set(answer?.labels ?? []))
				if let other = answer?.other {
					QuestionOtherAnswer(text: other, isMultiple: question.multiSelect)
				}
				if index < ask.questions.count - 1 { Divider() }
			}
			AskUserQuestionStatus(result: result, isAnswered: answers.contains { $0 != nil })
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding()
		.cardSurface(emphasis: result == nil ? .needsYou : nil)
	}
}

/// Below the questions: waiting for an answer, not answered (the call was denied or interrupted), or the result's text
/// when it named no answer QuadNode could read. Nothing once answered.
struct AskUserQuestionStatus: View {
	let result: ToolResult?
	let isAnswered: Bool

	var body: some View {
		if let result {
			if result.isError {
				Label("Not answered", systemImage: "xmark.circle")
					.font(.callout)
					.foregroundStyle(.secondary)
			} else if !isAnswered, !result.text.isEmpty {
				Text(result.text)
					.font(.callout)
					.foregroundStyle(.secondary)
					.textSelection(.enabled)
			}
		} else {
			Label("Waiting for an answer", systemImage: "exclamationmark.bubble")
				.font(.callout)
				.foregroundStyle(.needsYou)
		}
	}
}
