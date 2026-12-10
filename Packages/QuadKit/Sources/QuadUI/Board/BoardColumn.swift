import SwiftUI
import QuadSessions

/// One status lane: header, then its cards in a vertical scroll. Only Needs You sits on a tinted panel; the other lanes
/// are their header over the board's own background. A drop target only for cards whose done flag the drop would change
/// (`BoardDropTarget`). `onCollapse` (the expanded Done lane) makes the header collapse it back to its strip.
struct BoardColumn: View {
	let column: SessionBoard.Column
	let workspace: Workspace
	let onOpen: () -> Void
	var onCollapse: (() -> Void)? = nil
	@CornerRadius(.outer) private var cornerRadius

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			BoardColumnHeader(status: column.status, count: column.sessions.count, onCollapse: onCollapse)
				.padding()
			ScrollView {
				LazyVStack {
					ForEach(column.sessions) { session in
						SessionBoardCard(session: session, status: column.status, workspace: workspace, onOpen: onOpen)
					}
				}
				.padding([.horizontal, .bottom])
			}
			.overlay {
				if column.sessions.isEmpty { BoardColumnPlaceholder(status: column.status) }
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(column.status == .needsYou ? column.status.laneFill : .clear, in: .rect(cornerRadius: cornerRadius))
		.modifier(BoardDropTarget(status: column.status, workspace: workspace))
	}
}

struct BoardColumnPlaceholder: View {
	let status: SessionBoardStatus

	var body: some View {
		Text(message)
			.font(.callout)
			.foregroundStyle(.tertiary)
			.multilineTextAlignment(.center)
			.padding()
	}

	private var message: String {
		switch status {
		case .needsYou: "Nothing needs you"
		case .running: "Nothing running"
		case .unresolved: "Nothing unresolved"
		case .paused: "Nothing paused"
		case .done: "Drag a session here to mark it done"
		}
	}
}
