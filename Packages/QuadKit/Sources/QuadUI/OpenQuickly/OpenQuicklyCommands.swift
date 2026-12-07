import SwiftUI

/// File ▸ Open Quickly… (⇧⌘O), after the new-item commands, as in Xcode.
public struct OpenQuicklyCommands: Commands {
	let workspace: Workspace

	public init(workspace: Workspace) {
		self.workspace = workspace
	}

	public var body: some Commands {
		CommandGroup(after: .newItem) {
			Button("Open Quickly…") { workspace.showOpenQuickly() }
				.keyboardShortcut("o", modifiers: [.command, .shift])
		}
	}
}
