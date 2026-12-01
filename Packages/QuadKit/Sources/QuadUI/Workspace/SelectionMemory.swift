import SwiftUI
import QuadSessions
import SharedSettings

/// The stored session selected most recently (app-wide), re-selected at launch; empty when nothing is remembered.
struct SelectedSessionSetting: SettingsKey {
	static let defaultValue = ""
}

/// The pure decisions behind re-selecting, at launch, the session that was selected at the last quit.
enum SelectionMemory {
	/// What to select once the session list has loaded: an existing selection wins; otherwise the remembered session, if it still exists.
	static func restored(stored: String, current: SidebarSelection?, sessions: [SessionSummary]) -> SidebarSelection? {
		if let current { return current }
		guard !stored.isEmpty, sessions.contains(where: { $0.id == stored }) else { return nil }
		return .session(stored)
	}

	/// The session id to remember for a new selection: a hosted session's stored session id, or `previous` while it has none.
	static func stored(for selection: SidebarSelection?, hostedSessionID: String?, previous: String) -> String {
		switch selection {
		case .session(let id): id
		case .hosted: hostedSessionID ?? previous
		case nil: ""
		}
	}
}

extension Workspace {
	/// True for the change the launch restore made (once), so it isn't mistaken for the user picking a session.
	public func consumeRestoredSelection(_ selection: SidebarSelection?) -> Bool {
		defer { restoredSelection = nil }
		return selection != nil && selection == restoredSelection
	}
}

/// Remembers the selected session (in user defaults, so it survives a quit whatever the system's window-restoration
/// setting) and re-selects it once per window, after that window's first session list load.
struct SelectionRestoration: ViewModifier {
	let workspace: Workspace
	@Setting(SelectedSessionSetting.self) private var storedSession
	@State private var hasRestored = false

	func body(content: Content) -> some View {
		content
			.onChange(of: workspace.sessions.isEmpty, initial: true) { _, isEmpty in
				guard !isEmpty, !hasRestored else { return }
				hasRestored = true
				let restored = SelectionMemory.restored(stored: storedSession, current: workspace.selection, sessions: workspace.sessions)
				guard restored != workspace.selection else { return }
				workspace.restoredSelection = restored
				workspace.selection = restored
			}
			.onChange(of: workspace.selection) { _, new in
				let hostedID = if case .hosted(let id) = new { workspace.hostedSession(id: id)?.sessionId } else { String?.none }
				storedSession = SelectionMemory.stored(for: new, hostedSessionID: hostedID, previous: storedSession)
			}
	}
}
