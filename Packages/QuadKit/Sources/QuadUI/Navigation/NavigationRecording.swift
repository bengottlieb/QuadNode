import SwiftUI

/// Records each location the window shows for Back and Forward, and closes the board when the user picks a session
/// (not when the launch restore or a Back/Forward step changes the selection), in one handler so a pick made while the
/// board shows is one entry.
public struct NavigationRecording: ViewModifier {
	let workspace: Workspace
	@Binding var showsBoard: Bool

	public init(workspace: Workspace, showsBoard: Binding<Bool>) {
		self.workspace = workspace
		self._showsBoard = showsBoard
	}

	public func body(content: Content) -> some View {
		content
			.onChange(of: workspace.location(showsBoard: showsBoard), initial: true) { old, new in
				let settled = workspace.settleNavigation(from: old, to: new)
				if settled.showsBoard != showsBoard { showsBoard = settled.showsBoard }
			}
			.onChange(of: workspace.openQuickly == nil) { _, closed in
				if closed { workspace.recordNavigation(workspace.location(showsBoard: showsBoard)) }
			}
	}
}
