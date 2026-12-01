import SwiftUI
import QuadModels

/// A row, or a Compact-mode tool group.
struct TranscriptItemView: View {
	let item: TranscriptDisplayItem

	var body: some View {
		switch item {
		case .row(let row): TranscriptRowView(item: row)
		case .tools(let group): ToolGroupRow(group: group)
		}
	}
}

/// One transcript row, dispatched by kind.
struct TranscriptRowView: View {
	let item: TranscriptRow

	var body: some View {
		Group {
			switch item.kind {
			case .user(let text): MessageBubble(text: text, isUser: true, isStreaming: false)
			case .assistant(let text, let streaming): MessageBubble(text: text, isUser: false, isStreaming: streaming)
			case .thinking(let text, let streaming): ThinkingRow(text: text, isStreaming: streaming)
			case .tool(let call): ToolCallCard(call: call)
			case .notice(let text): NoticeRow(text: text, isError: false)
			case .compactSummary(let text): CompactSummaryRow(text: text)
			case .error(let text): NoticeRow(text: text, isError: true)
			case .turnEnd(let summary): TurnFooter(summary: summary)
			}
		}
		.padding(.leading, item.isSidechain ? indent : 0)
	}

	@ScaledMetric private var indent = 24
}
