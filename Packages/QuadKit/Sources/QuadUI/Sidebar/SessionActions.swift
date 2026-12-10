import SwiftUI
import QuadSessions

extension Workspace {
	func perform(_ action: SessionAction, on session: SessionSummary) {
		switch action {
		case .pin: metadata.togglePin(session.id)
		case .done: metadata.toggleDone(session.id)
		case .hide: toggleHidden(session)
		case .tags: tagEditorSession = session
		}
	}
}

/// Pin, done, hide and tag editing, from a row's context menu or the Session menu (⇧⌘ shortcuts on the selected session).
enum SessionAction: CaseIterable {
	case pin, done, hide, tags

	static let modifiers: EventModifiers = [.command, .shift]

	var key: Character {
		switch self {
		case .pin: "p"
		case .done: "d"
		case .hide: "h"
		case .tags: "t"
		}
	}

	func title(for metadata: SessionMetadata) -> String {
		switch self {
		case .pin: metadata.isPinned ? "Unpin" : "Pin"
		case .done: metadata.isDone ? "Mark as Not Done" : "Mark as Done"
		case .hide: metadata.isHidden ? "Unhide" : "Hide"
		case .tags: "Tags…"
		}
	}

	func symbolName(for metadata: SessionMetadata) -> String {
		switch self {
		case .pin: metadata.isPinned ? "pin.slash" : "pin"
		case .done: metadata.isDone ? "arrow.uturn.backward.circle" : SessionBoardStatus.done.symbolName
		case .hide: metadata.isHidden ? "eye" : "eye.slash"
		case .tags: "tag"
		}
	}
}

/// The context menu of a stored session's row.
struct SessionActionsMenu: View {
	let session: SessionSummary
	let workspace: Workspace

	var body: some View {
		let metadata = workspace.metadata.metadata(for: session.id)
		UnresolvedMenuSection(session: session, workspace: workspace)
		ForEach(SessionAction.allCases, id: \.self) { action in
			Button(action.title(for: metadata), systemImage: action.symbolName(for: metadata)) {
				workspace.perform(action, on: session)
			}
			.keyboardShortcut(KeyEquivalent(action.key), modifiers: SessionAction.modifiers)
		}
		CopySessionTitleButton(title: session.displayTitle)
		ShowInDesktopAppButton(workspace: workspace, session: session)
		#if os(macOS)
			ReviewWithCodexButton(workspace: workspace, subject: workspace.codexReviewSubject(for: session))
		#endif
		Divider()
		DeleteSessionButton(workspace: workspace, session: session)
	}
}
