import SwiftUI
import QuadSessions

/// The menu bar's Session menu: Pin, Done, Hide and Tags… for the sidebar's selected stored session
/// (⇧⌘P / ⇧⌘D / ⇧⌘H / ⇧⌘T), Open in Desktop App, Continue in QuadNode, Review with Codex… and Delete Session….
public struct SessionCommands: Commands {
	let workspace: Workspace

	public init(workspace: Workspace) {
		self.workspace = workspace
	}

	public var body: some Commands {
		CommandMenu("Session") {
			SessionCommandButtons(workspace: workspace)
		}
	}
}

struct SessionCommandButtons: View {
	let workspace: Workspace

	var body: some View {
		let session = workspace.selectedSession
		let metadata = session.map { workspace.metadata.metadata(for: $0.id) } ?? SessionMetadata()
		ForEach(SessionAction.allCases, id: \.self) { action in
			Button(action.title(for: metadata), systemImage: action.symbolName(for: metadata)) {
				guard let session else { return }
				workspace.perform(action, on: session)
			}
			.keyboardShortcut(KeyEquivalent(action.key), modifiers: SessionAction.modifiers)
			.disabled(session == nil)
		}
		if workspace.codexHistory != nil {
			Divider()
			Button("Refresh OpenAI History") { Task { await workspace.refreshCodexHistory() } }
				.keyboardShortcut("r")
				.disabled(workspace.isLoadingCodexHistory)
		}
		Divider()
		ShowInDesktopAppButton(workspace: workspace, sessionID: workspace.selectedDesktopSessionID, disablesWhenUnavailable: true)
		#if os(macOS)
			if session.map({ $0.provider == .claude }) ?? true { TakeOverButton(workspace: workspace, session: session) }
			ReviewWithCodexButton(workspace: workspace, subject: workspace.selectedCodexReviewSubject)
		#endif
		Divider()
		DeleteSessionButton(workspace: workspace, session: session)
	}
}
