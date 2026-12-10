import SwiftUI

/// A full-width card (`cardSurface`) for notices, in every mode, and for events in the reading style (Compact, Messages).
struct NoticeBox<Content: View>: View {
	@ViewBuilder let content: Content
	@ScaledMetric private var padding = 14

	var body: some View {
		content
			.readingFont(.secondary)
			.padding(padding)
			.frame(maxWidth: .infinity, alignment: .leading)
			.cardSurface()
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
