import SwiftUI
import QuadModels

/// One option of a question: a radio (single choice) or checkbox (multiple choice) mark, the label, its description and
/// preview. Chosen options show the filled mark in the tint.
struct QuestionOptionRow: View {
	let option: AskUserQuestion.Option
	let isMultiple: Bool
	let isChosen: Bool

	var body: some View {
		HStack(alignment: .firstTextBaseline) {
			QuestionMark(isMultiple: isMultiple, isChosen: isChosen)
			VStack(alignment: .leading) {
				Text(option.label)
					.fontWeight(isChosen ? .semibold : .regular)
				if let description = option.description {
					Text(MessageBubble.markdown(description))
						.font(.callout)
						.foregroundStyle(.secondary)
				}
				if let preview = option.preview {
					QuestionPreview(text: preview)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
	}
}

/// The radio or checkbox mark of an option (or of the user's own answer).
struct QuestionMark: View {
	let isMultiple: Bool
	let isChosen: Bool

	var body: some View {
		Image(systemName: symbolName)
			.foregroundStyle(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
	}

	private var symbolName: String {
		switch (isMultiple, isChosen) {
		case (true, true): "checkmark.square.fill"
		case (true, false): "square"
		case (false, true): "largecircle.fill.circle"
		case (false, false): "circle"
		}
	}
}

/// An option's preview (often an ASCII mockup), monospaced on the inset surface.
struct QuestionPreview: View {
	let text: String

	var body: some View {
		Text(text)
			.font(.caption.monospaced())
			.textSelection(.enabled)
			.padding(.horizontal)
			.padding(.vertical, verticalPadding)
			.frame(maxWidth: .infinity, alignment: .leading)
			.insetSurface()
	}

	@ScaledMetric private var verticalPadding = 6
}
