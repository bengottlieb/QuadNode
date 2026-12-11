import SwiftUI
import QuadModels

/// One question: its header chip and whether it takes one choice or several, the question, and its options. With
/// `onPick` the options are buttons (a hosted session's question card); without, they're marks of what was chosen.
struct QuestionSection: View {
	let question: AskUserQuestion.Question
	let chosen: Set<String>
	var onPick: ((String) -> Void)?

	var body: some View {
		VStack(alignment: .leading) {
			HStack {
				if let header = question.header { SessionBadge(title: header) }
				Text(question.multiSelect ? "Choose any" : "Choose one")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Text(MessageBubble.markdown(question.question.trimmingCharacters(in: .whitespacesAndNewlines)))
				.fontWeight(.medium)
				.textSelection(.enabled)
			ForEach(Array(question.options.enumerated()), id: \.offset) { _, option in
				let row = QuestionOptionRow(option: option, isMultiple: question.multiSelect, isChosen: chosen.contains(option.label))
				if let onPick {
					Button { onPick(option.label) } label: { row }
						.buttonStyle(.plain)
				} else {
					row
				}
			}
		}
	}
}

/// The user's own answer to a question (the "Other" choice), marked as chosen.
struct QuestionOtherAnswer: View {
	let text: String
	let isMultiple: Bool

	var body: some View {
		HStack(alignment: .firstTextBaseline) {
			QuestionMark(isMultiple: isMultiple, isChosen: true)
			VStack(alignment: .leading) {
				Text("Other").font(.caption).foregroundStyle(.secondary)
				Text(text).fontWeight(.semibold).textSelection(.enabled)
			}
		}
	}
}
