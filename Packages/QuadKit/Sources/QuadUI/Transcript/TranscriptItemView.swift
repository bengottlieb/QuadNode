import SwiftUI
import QuadModels

/// A row, or a Compact-mode tool group.
struct TranscriptItemView: View {
	let item: TranscriptDisplayItem

	var body: some View {
		switch item {
		case .row(let row): TranscriptRowView(item: row)
		case .tools(let group): ToolGroupRow(group: group)
		case .reply(let row):
			VStack(alignment: .leading) {
				TranscriptRowView(item: row)
				if case .assistant(let text, _) = row.kind { ReplyFooter(text: text, date: row.date) }
			}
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
			case .queuedPrompt(let text): MessageBubble(text: text, isUser: true, isStreaming: false, caption: "Sent during turn")
			case .userImage(let image): ImagePromptBubble(image: image)
			case .event(let event): EventRow(id: item.id, event: event)
			case .assistant(let text, let streaming): MessageBubble(text: text, isUser: false, isStreaming: streaming)
			case .thinking(let text, let streaming): ThinkingRow(id: item.id, text: text, isStreaming: streaming)
			case .tool(let call):
				if let wrapUp = item.wrapUp {
					WrapUpCard(id: item.id, wrapUp: wrapUp)
				} else if let ask = call.askUserQuestion {
					AskUserQuestionCard(id: item.id, ask: ask, result: call.result)
				} else {
					ToolCallCard(call: call)
				}
			case .notice(let text): NoticeRow(text: text, isError: false)
			case .compactSummary(let text): CompactSummaryRow(id: item.id, text: text)
			case .error(let text): NoticeRow(text: text, isError: true)
			case .turnEnd(let summary): TurnFooter(summary: summary)
			}
		}
		.padding(.leading, item.isSidechain ? indent : 0)
	}

	@ScaledMetric private var indent = 24
}
