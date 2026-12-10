import SwiftUI
import QuadSessions

/// The Done lane collapsed (`BoardShowsDoneLaneSetting` off): its symbol, name and count over the hint, in a dashed
/// outline as tall as the board and only as wide as its header. Still a drop target with the lane's rules
/// (`BoardDropTarget`); clicking it expands the lane.
struct BoardDoneStrip: View {
	let column: SessionBoard.Column
	let workspace: Workspace
	let expand: () -> Void
	/// The header's width, which the hint wraps to.
	@State private var headerWidth: CGFloat?
	@CornerRadius(.outer) private var cornerRadius

	var body: some View {
		Button(action: expand) {
			VStack {
				BoardDoneStripHeader(status: column.status, count: column.sessions.count)
					.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { headerWidth = $0 }
				Text("Drop here to mark done")
					.font(.caption)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.fixedSize(horizontal: false, vertical: true)
					.frame(width: headerWidth)
				Spacer(minLength: 0)
			}
			.padding()
			.frame(maxHeight: .infinity)
			.contentShape(.rect(cornerRadius: cornerRadius))
		}
		.buttonStyle(.plain)
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
		.modifier(BoardDropTarget(status: column.status, workspace: workspace))
		.help("Show the \(column.status.displayName) lane")
		.accessibilityLabel("\(column.status.displayName), \(column.sessions.count) sessions")
		.accessibilityHint("Shows the lane")
	}
}

/// The strip's symbol and name in the lane's colour, then its count.
struct BoardDoneStripHeader: View {
	let status: SessionBoardStatus
	let count: Int

	var body: some View {
		HStack {
			Image(systemName: status.symbolName)
			Text(status.displayName)
			Text(count, format: .number)
				.monospacedDigit()
				.foregroundStyle(.secondary)
		}
		.font(.headline)
		.foregroundStyle(status.tint)
		.lineLimit(1)
		.fixedSize()
	}
}
