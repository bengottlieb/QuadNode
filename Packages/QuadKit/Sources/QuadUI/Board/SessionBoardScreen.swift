import SwiftUI
import QuadSessions

/// The status board: Needs You, Running, Unresolved, Paused and Done side by side. Clicking a card selects its session;
/// dragging a card into or out of Done marks it done or not done.
public struct SessionBoardScreen: View {
	let workspace: Workspace
	/// Called after a card was opened, to switch back to the detail view.
	let onOpen: () -> Void

	public init(workspace: Workspace, onOpen: @escaping () -> Void) {
		self.workspace = workspace
		self.onOpen = onOpen
	}

	public var body: some View {
		HStack(alignment: .top) {
			ForEach(workspace.board().columns) { column in
				BoardColumn(column: column, workspace: workspace, onOpen: onOpen)
			}
		}
		.padding()
	}
}
