import SwiftUI
import QuadModels

/// Scrolling list of transcript rows (Full, Compact and Messages modes). Follows the bottom while content or the
/// viewport changes (streaming), unless the user has scrolled up; scrolling back to the bottom re-pins it.
/// Setting `scrollTarget` scrolls to that item (a turn's prompt) and unpins.
public struct TranscriptView: View {
	let items: [TranscriptDisplayItem]
	@Binding var scrollTarget: String?
	@State private var position = ScrollPosition(edge: .bottom)
	@State private var isAtBottom = true
	@State private var isPinned: Bool
	@ScaledMetric private var bottomTolerance = 24
	@Environment(\.transcriptReadingStyle) private var isReadingStyle
	/// The reading text size; the column is about 80 characters of it.
	@ScaledMetric(relativeTo: .body) private var readingSize = ReadingFont.baseSize
	@ScaledMetric private var readingSpacing = 20

	public init(items: [TranscriptRow], mode: TranscriptMode = .full) {
		self.init(items: TranscriptDisplayItem.items(items, mode: mode), scrollTarget: .constant(nil))
	}

	init(items: [TranscriptDisplayItem], scrollTarget: Binding<String?>) {
		self.items = items
		_scrollTarget = scrollTarget
		_isPinned = State(initialValue: scrollTarget.wrappedValue == nil)
	}

	public var body: some View {
		if items.isEmpty {
			ContentUnavailableView("No Messages", systemImage: "bubble.left.and.bubble.right")
				.frame(maxHeight: .infinity)
		} else {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: isReadingStyle ? readingSpacing : nil) {
					ForEach(items) { item in
						TranscriptItemView(item: item)
					}
				}
				.scrollTargetLayout()
				.environment(\.answerableWrapUpID, WrapUpPlacement.answerableID(items))
				.environment(\.answerableQuestionID, QuestionPlacement.answerableID(items))
				.readingFont(.body)
				.frame(maxWidth: isReadingStyle ? readingSize * ReadingFont.columnEms : .infinity)
				.padding()
				.frame(maxWidth: .infinity)
			}
			.background(isReadingStyle ? AnyShapeStyle(.background) : AnyShapeStyle(.clear))
			.scrollPosition($position)
			.onAppear { reveal(scrollTarget) }
			.onChange(of: scrollTarget) { _, target in reveal(target) }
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
				// To the last row, not the bottom edge: the edge is the lazy stack's height estimate, and after a big jump
				// (a remote transcript's backfill) chasing it could leave the view scrolled where nothing is drawn, blank.
				if isPinned, let last = items.last { position.scrollTo(id: last.id, anchor: .bottom) }
			}
		}
	}

	private func reveal(_ target: String?) {
		guard let target else { return }
		isPinned = false
		position.scrollTo(id: target, anchor: .top)
		scrollTarget = nil
	}
}

#if DEBUG
	#Preview("Transcript") {
		TranscriptView(items: PreviewData.rows)
	}
#endif
