import SwiftUI
import QuadModels

/// Scrolling list of chat rows. Follows the bottom while content or the viewport changes (streaming),
/// unless the user has scrolled up; scrolling back to the bottom re-pins it.
public struct ConversationView: View {
	let items: [ChatItem]
	@State private var position = ScrollPosition(edge: .bottom)
	@State private var isAtBottom = true
	@State private var isPinned = true
	@ScaledMetric private var bottomTolerance = 24

	public init(items: [ChatItem]) {
		self.items = items
	}

	public var body: some View {
		if items.isEmpty {
			ContentUnavailableView("No Messages", systemImage: "bubble.left.and.bubble.right")
				.frame(maxHeight: .infinity)
		} else {
			ScrollView {
				LazyVStack(alignment: .leading) {
					ForEach(items) { item in
						ChatItemRow(item: item)
					}
				}
				.padding()
			}
			.scrollPosition($position)
			.defaultScrollAnchor(.bottom)
			.onScrollGeometryChange(for: Bool.self) { geometry in
				geometry.visibleRect.maxY >= geometry.contentSize.height - bottomTolerance
			} action: { _, atBottom in
				isAtBottom = atBottom
				if atBottom { isPinned = true }
			}
			.onScrollPhaseChange { old, new in
				if new == .interacting { isPinned = false }
				if new == .idle, old == .interacting || old == .decelerating { isPinned = isAtBottom }
			}
			.onScrollGeometryChange(for: CGFloat.self) { geometry in
				geometry.contentSize.height - geometry.containerSize.height
			} action: { _, _ in
				if isPinned { position.scrollTo(edge: .bottom) }
			}
		}
	}
}

/// One chat row, dispatched by kind.
struct ChatItemRow: View {
	let item: ChatItem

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

#if DEBUG
	#Preview("Conversation") {
		ConversationView(items: PreviewData.conversation)
	}
#endif
