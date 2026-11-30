import SwiftUI

/// A user message (tinted bubble, trailing) or an assistant message (plain, full width).
/// Markdown is rendered inline (bold, code, links), whitespace kept.
struct MessageBubble: View {
	let text: String
	let isUser: Bool
	let isStreaming: Bool
	@ScaledMetric private var gutter = 48
	@ScaledMetric private var cornerRadius = 12

	var body: some View {
		if isUser {
			HStack {
				Spacer(minLength: gutter)
				Text(Self.markdown(text))
					.textSelection(.enabled)
					.padding()
					.background(.tint.opacity(0.18), in: .rect(cornerRadius: cornerRadius))
			}
		} else {
			HStack(alignment: .firstTextBaseline) {
				Text(Self.markdown(text))
					.textSelection(.enabled)
				if isStreaming { ProgressView().controlSize(.mini) }
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}
	}

	static func markdown(_ text: String) -> AttributedString {
		let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
		return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
	}
}
