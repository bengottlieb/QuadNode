import SwiftUI
import QuadSessions
import SharedSettings

/// The stored session selected most recently (app-wide), re-selected at launch; empty when nothing is remembered.
struct SelectedSessionSetting: SettingsKey {
	static let defaultValue = ""
}

/// The pure decisions behind re-selecting, at launch, the session that was selected at the last quit.
enum SelectionMemory {
	/// What to select once the session list has loaded: an existing selection wins; otherwise the remembered session, if it
	/// still exists on this Mac (a remembered remote session isn't restored, even once its node shows up).
	static func restored(stored: String, current: SidebarSelection?, sessions: [SessionSummary]) -> SidebarSelection? {
		if let current { return current }
		guard !stored.isEmpty, sessions.contains(where: { $0.id == stored && !$0.isRemote }) else { return nil }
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
/// setting) and re-selects it once per window, once its provider has loaded the remembered session.
struct SelectionRestoration: ViewModifier {
	let workspace: Workspace
	@Setting(SelectedSessionSetting.self) private var storedSession
	@State private var hasRestored = false

	func body(content: Content) -> some View {
		let candidate = hasRestored ? nil : SelectionMemory.restored(stored: storedSession, current: workspace.selection, sessions: workspace.sessions)
		content
			.onChange(of: candidate, initial: true) { _, restored in
				guard let restored, !hasRestored else { return }
				hasRestored = true
				guard workspace.selection == nil else { return }
				workspace.restoredSelection = restored
				workspace.selection = restored
			}
			.onChange(of: workspace.selection) { _, new in
				let hostedID = if case .hosted(let id) = new { workspace.hostedSession(id: id)?.sessionId } else { String?.none }
				storedSession = SelectionMemory.stored(for: new, hostedSessionID: hostedID, previous: storedSession)
			}
	}
}
