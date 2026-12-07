import SwiftUI

/// The toolbar's Back and Forward buttons (⌘[ and ⌘]), restoring a location's selection, project filter and board together.
public struct NavigationButtons: View {
	let workspace: Workspace
	@Binding var showsBoard: Bool

	public init(workspace: Workspace, showsBoard: Binding<Bool>) {
		self.workspace = workspace
		self._showsBoard = showsBoard
	}

	public var body: some View {
		Button("Back", systemImage: "chevron.left") { show(workspace.goBack()) }
			.keyboardShortcut("[")
			.help("Go back (⌘[)")
			.disabled(!workspace.canGoBack)
		Button("Forward", systemImage: "chevron.right") { show(workspace.goForward()) }
			.keyboardShortcut("]")
			.help("Go forward (⌘])")
			.disabled(!workspace.canGoForward)
	}

	private func show(_ location: NavigationLocation?) {
		if let location { showsBoard = location.showsBoard }
	}
}
