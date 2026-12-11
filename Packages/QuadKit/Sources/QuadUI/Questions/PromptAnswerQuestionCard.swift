import SwiftUI
import QuadModels

/// The newest unanswered question of a session another app has open (here or on another Mac), or one nothing runs:
/// picking options (or typing one's own answer) selects them here, then one button takes the session over and sends the
/// answers as its next prompt (`AskUserQuestion.answerPrompt`) by the turn-ending box's route (`NextPromptRoute`). Where
/// that can't be done the button is off and says why.
struct PromptAnswerQuestionCard: View {
	let ask: AskUserQuestion
	let route: NextPromptRoute
	@State private var choices: QuestionChoices
	@State private var sentID: UUID?

	/// `choices`: what starts selected (nothing, except when rendered for a check).
	init(ask: AskUserQuestion, route: NextPromptRoute, choices: QuestionChoices = QuestionChoices()) {
		self.ask = ask
		self.route = route
		_choices = State(initialValue: choices)
	}

	var body: some View {
		VStack(alignment: .leading) {
			ForEach(Array(ask.questions.enumerated()), id: \.offset) { index, question in
				QuestionSection(question: question, chosen: choices.chosen[index] ?? []) { label in
					choices.pick(label, question: index, isMultiple: question.multiSelect)
				}
				TextField("Other answer", text: typedBinding(question: index))
					.textFieldStyle(.roundedBorder)
				if index < ask.questions.count - 1 { Divider() }
			}
			if choices.isEmpty {
				AskUserQuestionStatus(result: nil, isAnswered: false)
			} else {
				QuestionTakeOverButton(route: route, answers: choices.answers(to: ask), sentID: $sentID) { ask.answerPrompt($0) }
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding()
		.cardSurface(emphasis: .needsYou)
	}

	private func typedBinding(question index: Int) -> Binding<String> {
		Binding { choices.typed[index] ?? "" } set: { choices.type($0, question: index, isMultiple: ask.questions[index].multiSelect) }
	}
}

/// "Have QuadNode take over the session": sends the prompt by the route's responder. Off while the route has none (its
/// reason below), not every question has an answer yet, the responder is off, or a sent answer is on its way or arrived.
/// Once it can be pressed, the responder's caption shows below it (the warning, while the other app still waits on it).
struct QuestionTakeOverButton: View {
	let route: NextPromptRoute
	/// Nil until every question has an answer.
	let answers: [String: String]?
	@Binding var sentID: UUID?
	let prompt: ([String: String]) -> String

	var body: some View {
		let responder = route.responder
		let progress = sentID.flatMap { responder?.status($0) }
		VStack(alignment: .leading) {
			HStack {
				Button("Have QuadNode take over the session") {
					guard let answers, let responder else { return }
					sentID = responder.send(prompt(answers))
				}
				.buttonStyle(.borderedProminent)
				.disabled(answers == nil || responder?.isEnabled != true || progress == .sending || progress == .sent)
				if progress == .sending { ProgressView().controlSize(.small) }
			}
			if let caption = QuestionTakeOverButton.caption(route: route, isComplete: answers != nil, progress: progress) {
				Text(caption)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	/// Why the button is off, why a sent answer didn't go through, or else the route's own caption (where the answer goes,
	/// or the warning not to answer it in the other app too); nil when there's nothing to say.
	static func caption(route: NextPromptRoute, isComplete: Bool, progress: WrapUpResponder.Progress?) -> String? {
		if case .unavailable(let reason) = route { return reason }
		if case .problem(let problem)? = progress { return problem }
		return isComplete ? route.responder?.caption : "Answer every question first."
	}
}
