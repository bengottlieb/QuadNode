import SwiftUI
import QuadSessions

/// One status column: header, then its cards in a vertical scroll. A drop target only for cards whose done
/// flag the drop would change (into Done, or out of it).
struct BoardColumn: View {
	let column: SessionBoard.Column
	let workspace: Workspace
	let onOpen: () -> Void
	@State private var isTargeted = false
	@ScaledMetric private var cornerRadius = 10

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			BoardColumnHeader(status: column.status, count: column.sessions.count)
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
		.background(column.status == .needsYou ? Color.orange.opacity(0.12) : Color.secondary.opacity(0.08), in: .rect(cornerRadius: cornerRadius))
		.overlay {
			if isTargeted { RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color.accentColor, lineWidth: 2) }
		}
		.dropDestination(for: String.self) { ids, session in
			guard session.localSession != nil else { return }
			workspace.metadata.applyBoardDrop(ids, onto: column.status)
			isTargeted = false
		}
		#if os(macOS)
			.dropConfiguration { session in DropConfiguration(operation: accepts(session) ? .move : .forbidden) }
			.onDropSessionUpdated { session in
				switch session.phase {
				case .entering, .active: isTargeted = accepts(session)
				default: isTargeted = false
				}
			}
		#endif
	}

	private func accepts(_ session: DropSession) -> Bool {
		let ids = session.localSession?.draggedItemIDs(for: String.self) ?? []
		return !workspace.metadata.boardDropChanges(ids, onto: column.status).isEmpty
	}
}

/// Every column fits its header against the longest lane name, so all columns drop the icon or step down a font
/// size together and titles stay whole and the same size.
struct BoardColumnHeader: View {
	let status: SessionBoardStatus
	let count: Int

	var body: some View {
		ViewThatFits(in: .horizontal) {
			BoardColumnHeaderRow(status: status, count: count, font: .headline, showsIcon: true)
			BoardColumnHeaderRow(status: status, count: count, font: .headline, showsIcon: false)
			BoardColumnHeaderRow(status: status, count: count, font: .subheadline.weight(.semibold), showsIcon: false)
			BoardColumnHeaderRow(status: status, count: count, font: .footnote.weight(.semibold), showsIcon: false)
		}
		.foregroundStyle(status == .needsYou ? Color.orange : Color.primary)
	}
}

struct BoardColumnHeaderRow: View {
	let status: SessionBoardStatus
	let count: Int
	let font: Font
	let showsIcon: Bool

	var body: some View {
		HStack {
			if showsIcon { Image(systemName: status.symbolName) }
			ZStack(alignment: .leading) {
				Text(SessionBoardStatus.unresolved.displayName).hidden()
				Text(status.displayName)
			}
			.font(font)
			.lineLimit(1)
			.fixedSize()
			Spacer()
			ZStack(alignment: .trailing) {
				Text("000").hidden()
				Text(count, format: .number)
			}
			.font(.subheadline.monospacedDigit())
			.foregroundStyle(.secondary)
			.lineLimit(1)
			.fixedSize()
		}
		.font(font)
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
