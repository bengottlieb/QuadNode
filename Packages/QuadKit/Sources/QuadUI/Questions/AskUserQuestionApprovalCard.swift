import SwiftUI
import QuadModels

/// A hosted session's `can_use_tool` request for `AskUserQuestion`, answered here: pick an option (a lone single-choice
/// question is answered by the pick), toggle options of a multiple-choice one, or type an answer of your own, then
/// Submit. The answer is an allow whose `updatedInput` adds `answers` (`AskUserQuestion.answeredInput`, docs/protocol.md
/// §2); Deny declines the question.
struct AskUserQuestionApprovalCard: View {
	let request: PermissionRequest
	let ask: AskUserQuestion
	/// Requests waiting behind this one.
	let queuedCount: Int
	let onDecision: (PermissionDecision) -> Void
	@State private var choices = QuestionChoices()

	var body: some View {
		VStack(alignment: .leading) {
			AskUserQuestionHeader(request: request, questionCount: ask.questions.count, queuedCount: queuedCount)
			ForEach(Array(ask.questions.enumerated()), id: \.offset) { index, question in
				QuestionSection(question: question, chosen: choices.chosen[index] ?? []) { label in pick(label, question: index) }
				TextField("Other answer", text: typedBinding(question: index))
					.textFieldStyle(.roundedBorder)
					.onSubmit(submit)
				if index < ask.questions.count - 1 { Divider() }
			}
			HStack {
				Spacer()
				Button("Deny", role: .destructive) { onDecision(.deny(message: "The user declined to answer the question.")) }
					.keyboardShortcut(.escape, modifiers: [])
					.help("Decline to answer (Esc).")
				Button("Submit", action: submit)
					.keyboardShortcut(.return, modifiers: [.command, .shift])
					.buttonStyle(.borderedProminent)
					.disabled(choices.answers(to: ask) == nil)
					.help("Send your answers to the agent (⇧⌘↩).")
			}
		}
		.padding()
		.cardSurface(emphasis: .needsYou)
	}

	private func pick(_ label: String, question index: Int) {
		let isMultiple = ask.questions[index].multiSelect
		choices.pick(label, question: index, isMultiple: isMultiple)
		if ask.questions.count == 1, !isMultiple { submit() }
	}

	private func typedBinding(question index: Int) -> Binding<String> {
		Binding { choices.typed[index] ?? "" } set: { choices.type($0, question: index, isMultiple: ask.questions[index].multiSelect) }
	}

	private func submit() {
		guard let answers = choices.answers(to: ask) else { return }
		onDecision(.allow(updatedInput: AskUserQuestion.answeredInput(request.input, answers: answers)))
	}
}

/// What the card asks for, whether a subagent asks, and the queue position.
struct AskUserQuestionHeader: View {
	let request: PermissionRequest
	let questionCount: Int
	let queuedCount: Int

	var body: some View {
		HStack {
			Label(questionCount == 1 ? "Answer the agent’s question" : "Answer the agent’s questions", systemImage: "exclamationmark.bubble.fill")
				.font(.headline)
				.foregroundStyle(.needsYou)
			Spacer()
			if request.agentId != nil {
				Text("Subagent").font(.caption).foregroundStyle(.secondary)
			}
			if queuedCount > 0 {
				Text("\(queuedCount) more waiting").font(.caption).foregroundStyle(.secondary)
			}
		}
	}
}
