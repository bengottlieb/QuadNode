import SwiftUI

/// Reading style (Compact, Messages): a full-width rounded box with a hairline border, for notices and events.
struct NoticeBox<Content: View>: View {
	@ViewBuilder let content: Content
	@ScaledMetric private var cornerRadius = 12
	@ScaledMetric private var padding = 14

	var body: some View {
		content
			.readingFont(.secondary)
			.padding(padding)
			.frame(maxWidth: .infinity, alignment: .leading)
			.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
	}
}

extension View {
	/// In a NoticeBox when the transcript uses the reading style, else as is.
	func noticeBoxInReadingStyle() -> some View {
		modifier(NoticeBoxModifier())
	}
}

private struct NoticeBoxModifier: ViewModifier {
	@Environment(\.transcriptReadingStyle) private var isReadingStyle

	func body(content: Content) -> some View {
		if isReadingStyle {
			NoticeBox { content }
		} else {
			content
		}
	}
}
