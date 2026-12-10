import SwiftUI
import QuadSessions

/// Makes a lane (or the collapsed Done strip) a drop target, only for cards whose done flag the drop would change (into
/// Done, or out of it: `boardDropChanges`), outlined in the accent colour while such a drag is over it.
struct BoardDropTarget: ViewModifier {
	let status: SessionBoardStatus
	let workspace: Workspace
	@State private var isTargeted = false
	@CornerRadius(.outer) private var cornerRadius

	func body(content: Content) -> some View {
		content
			.overlay {
				if isTargeted { RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color.accentColor, lineWidth: 2) }
			}
			.dropDestination(for: String.self) { ids, session in
				guard session.localSession != nil else { return }
				workspace.metadata.applyBoardDrop(ids, onto: status)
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
		return !workspace.metadata.boardDropChanges(ids, onto: status).isEmpty
	}
}
