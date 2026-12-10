import SwiftUI

/// A user message (grey rounded bubble, trailing) or an assistant message (plain Markdown blocks, full width).
/// A caption goes under a user bubble.
struct MessageBubble: View {
	let text: String
	let isUser: Bool
	let isStreaming: Bool
	var caption: String?
	@ScaledMetric private var gutter = 48

	var body: some View {
		if isUser {
			HStack {
				Spacer(minLength: gutter)
				VStack(alignment: .trailing) {
					UserBubble {
						Text(Self.markdown(text))
							.textSelection(.enabled)
					}
					if let caption {
						Text(caption)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
			}
		} else {
			VStack(alignment: .leading) {
				MarkdownView(text: text)
				if isStreaming { ProgressView().controlSize(.small) }
			}
		}
	}

	static func markdown(_ text: String) -> AttributedString {
		MarkdownInline.attributed(text)
	}
}

/// The rounded grey background of the user's own messages.
struct UserBubble<Content: View>: View {
	@ViewBuilder let content: Content
	@CornerRadius(.outer) private var cornerRadius
	@ScaledMetric private var horizontalPadding = 16
	@ScaledMetric private var verticalPadding = 10

	var body: some View {
		content
			.padding(.horizontal, horizontalPadding)
			.padding(.vertical, verticalPadding)
			.background(.fill.tertiary, in: .rect(cornerRadius: cornerRadius))
	}
}
