import SwiftUI
import SharedSettings
import QuadSessions

/// The status board: Needs You, Running, Unresolved and Paused side by side, sharing the width, then Done, a narrow strip
/// until clicked (`BoardShowsDoneLaneSetting`). Clicking a card selects its session; dragging a card into or out of Done
/// marks it done or not done.
public struct SessionBoardScreen: View {
	let workspace: Workspace
	/// Called after a card was opened, to switch back to the detail view.
	let onOpen: () -> Void
	@Setting(BoardShowsDoneLaneSetting.self) private var showsDoneLane

	public init(workspace: Workspace, onOpen: @escaping () -> Void) {
		self.workspace = workspace
		self.onOpen = onOpen
	}

	public var body: some View {
		HStack(alignment: .top) {
			ForEach(workspace.board().columns) { column in
				if column.status == .done && !showsDoneLane {
					BoardDoneStrip(column: column, workspace: workspace) { showsDoneLane = true }
				} else {
					BoardColumn(column: column, workspace: workspace, onOpen: onOpen, onCollapse: column.status == .done ? { showsDoneLane = false } : nil)
				}
			}
		}
		.padding()
	}
}
