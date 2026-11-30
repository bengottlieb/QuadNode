import Foundation
import Observation
import QuadModels
import QuadSessions

/// What the sidebar has selected: a stored session, or a chat started in QuadNode.
public enum SidebarSelection: Hashable, Sendable {
	case session(String)
	case chat(UUID)
}

/// App-wide state: the stored sessions, the chats running in QuadNode, and the selection.
@MainActor @Observable public final class Workspace {
	public let store: any SessionStore
	public internal(set) var sessions: [SessionSummary] = []
	public internal(set) var loadError: String?
	public internal(set) var isLoading = false
	public var searchText = ""
	public var selection: SidebarSelection?
	public internal(set) var chats: [ChatModel] = []
	/// The agent CLI reports it isn't signed in (checked at launch and after an auth failure).
	public internal(set) var isSignedOut = false

	public init(store: any SessionStore) {
		self.store = store
	}
}
