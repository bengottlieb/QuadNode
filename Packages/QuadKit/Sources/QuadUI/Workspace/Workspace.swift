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
	/// The sidebar's smart collection, tags and search text.
	public var filter = SessionFilter()
	public var selection: SidebarSelection?
	/// The stored session whose tags the sidebar's sheet is editing.
	public var tagEditorSession: SessionSummary?
	public internal(set) var chats: [ChatModel] = []
	/// The agent CLI reports it isn't signed in (checked at launch and after an auth failure).
	public internal(set) var isSignedOut = false
	/// Tags, done and pinned state (in memory unless the app passes `SessionMetadataStore.standard()`).
	public let metadata: SessionMetadataStore
	/// Groups sessions by repository for the sidebar tree.
	public let projects: RepoResolver

	public init(store: any SessionStore, metadata: SessionMetadataStore = SessionMetadataStore(), projects: RepoResolver = RepoResolver()) {
		self.store = store
		self.metadata = metadata
		self.projects = projects
	}
}
