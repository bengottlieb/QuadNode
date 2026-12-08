import SwiftUI
import QuadModels

/// The desktop app's turn-ending box: the recap, then the question and the choices it offered. The newest unanswered
/// box gets working choices (`WrapUpChoiceButtons`) where the screen set a `WrapUpResponder` (a hosted session, a stored
/// session here that can be resumed or continued in QuadNode, a session on another Mac that takes prompts); otherwise
/// they're labels, and the user's answer shows as the next prompt.
struct WrapUpCard: View {
	let id: String
	let wrapUp: WrapUp
	@Environment(\.wrapUpResponder) private var responder
	@Environment(\.answerableWrapUpID) private var answerableID
	@ScaledMetric private var cornerRadius = 12

	var body: some View {
		VStack(alignment: .leading) {
			if let recap = wrapUp.recap {
				Text(MessageBubble.markdown(recap))
					.foregroundStyle(.secondary)
					.textSelection(.enabled)
			}
			if let ask = wrapUp.ask {
				Text(MessageBubble.markdown(ask))
					.textSelection(.enabled)
					.padding(.top, wrapUp.recap == nil ? 0 : nil)
			}
			if !wrapUp.actions.isEmpty {
				if let responder, id == answerableID {
					WrapUpChoiceButtons(labels: wrapUp.actions, responder: responder)
				} else {
					WrapUpChoices(labels: wrapUp.actions)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding()
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
	}
}

/// The choices the question offered, as labels: an answered box, or one this Mac can't answer.
struct WrapUpChoices: View {
	let labels: [String]
	@ScaledMetric private var verticalPadding = 4

	var body: some View {
		HStack {
			ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
				Text(label)
					.font(.callout)
					.padding(.horizontal)
					.padding(.vertical, verticalPadding)
					.background(.background.secondary, in: .capsule)
			}
		}
	}
}
