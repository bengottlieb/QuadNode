import SwiftUI
import QuadModels

/// A slash or `!` command, a background task's notification, a host note, ...: one line, expandable to its detail.
struct EventRow: View {
	let id: String
	let event: TranscriptEvent

	var body: some View {
		Group {
			if event.detail.isEmpty {
				EventLabel(event: event)
			} else {
				ExpandableRow(id: id) {
					EventLabel(event: event)
				} content: {
					Text(event.detail)
						.font(.callout.monospaced())
						.foregroundStyle(.secondary)
						.textSelection(.enabled)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
			}
		}
		.noticeBoxInReadingStyle()
	}
}

private struct EventLabel: View {
	let event: TranscriptEvent
	@Environment(\.transcriptReadingStyle) private var isReadingStyle
	@ScaledMetric(relativeTo: .body) private var readingSize = ReadingFont.baseSize

	var body: some View {
		Label {
			Text(event.title)
				.foregroundStyle(isReadingStyle ? .primary : .secondary)
		} icon: {
			Image(systemName: symbol).foregroundStyle(.secondary)
		}
		.font(isReadingStyle ? (event.isUserAction ? ReadingFont.code : .secondary).font(isReadingStyle: true, body: readingSize) : event.isUserAction ? .callout.monospaced() : .callout)
		.lineLimit(1)
		.truncationMode(.tail)
		.frame(maxWidth: .infinity, alignment: event.isUserAction && !isReadingStyle ? .trailing : .leading)
	}

	private var symbol: String {
		switch event.kind {
		case .command: "slash.circle"
		case .shell: "terminal"
		case .output: "text.alignleft"
		case .taskNotification: "bell"
		case .hostNote: "link"
		case .sessionMessage: "envelope"
		case .other: "info.circle"
		}
	}
}
