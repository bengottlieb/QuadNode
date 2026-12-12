import Foundation
import Observation
import QuadLink
import QuadModels
import QuadSessions

/// What the sidebar has selected: a stored session, or a hosted session started in QuadNode.
public enum SidebarSelection: Hashable, Sendable {
	case session(String)
	case hosted(UUID)
}

/// App-wide state: the stored sessions, the hosted sessions running in QuadNode, and the selection.
@MainActor @Observable public final class Workspace {
	public let store: any SessionStore
	let codexHistory: (any CodexHistoryReading)?
	public internal(set) var codexHistoryError: String?
	public internal(set) var isLoadingCodexHistory = false
	/// All loaded summaries, including automations hidden from browsing.
	var allSessions: [SessionSummary] = []
	public var showsAutomationSessions = false {
		didSet {
			if oldValue != showsAutomationSessions { updateVisibleSessions() }
		}
	}
	public internal(set) var sessions: [SessionSummary] = [] {
		didSet { resolutionCarriers = nil }
	}
	/// The sessions carrying their working copy's pending changes, computed on demand (`Workspace+Resolution`); cleared
	/// when `sessions`, `workingCopies` or `movedAway` change.
	@ObservationIgnored var resolutionCarriers: Set<String>?
	public internal(set) var loadError: String?
	public internal(set) var isLoading = false
	/// The sidebar's smart collection, tags and search text.
	public var filter = SessionFilter(collection: .active)
	/// The Open Quickly panel while it's shown (`Workspace+OpenQuickly`).
	public internal(set) var openQuickly: OpenQuicklyState?
	public var selection: SidebarSelection?
	/// The selection the launch restore just made (see `consumeRestoredSelection(_:)`).
	@ObservationIgnored var restoredSelection: SidebarSelection?
	/// The app-lifetime loops `startBackgroundWork()` started (empty until then).
	@ObservationIgnored var backgroundWork: [Task<Void, Never>] = []
	/// The locations shown so far, for Back and Forward (`Workspace+Navigation`).
	var navigation = NavigationHistory()
	/// The stored session whose tags the sidebar's sheet is editing.
	public var tagEditorSession: SessionSummary?
	public internal(set) var hostedSessions: [HostedSession] = []
	var openingSessionIDs: Set<String> = []
	@ObservationIgnored var closingHostedIDs: Set<UUID> = []
	/// Detailed statuses of sessions with a live or stale owner, by session id (see `status(for:)`).
	public internal(set) var processStatuses: [String: SessionProcessStatus] = [:]
	/// The session guard's hooks are installed; taking over a session another app owns needs them.
	public internal(set) var isGuardInstalled = false
	/// Read `isGuardInstalled` from the CLI's settings (demo mode sets it directly instead).
	var checksGuard = true
	/// The session the Continue in QuadNode confirmation asks about.
	public var takeOverRequest: SessionSummary?
	/// Why a confirmed Continue in QuadNode was refused after all (the session changed in the meantime).
	public var takeOverRefusal: String?
	/// The session the Delete Session confirmation asks about.
	public var deleteRequest: SessionSummary?
	/// Why the last delete failed.
	public var deleteError: String?
	/// Cached availability for desktop-opening controls. The action checks ownership again when clicked.
	public internal(set) var desktopSessions: DesktopAppLink.Index = [:] {
		didSet { desktopProfileCount = DesktopAppLink.profileCount(index: desktopSessions) }
	}
	/// Distinct desktop app profiles in `desktopSessions`; rows only name their profile when there's more than one.
	var desktopProfileCount = 0
	var desktopChoices: [DesktopAppLink.Destination] = []
	var desktopOpenError: String?
	/// The agent CLI reports it isn't signed in (checked at launch and after an auth failure).
	public internal(set) var isSignedOut = false
	/// Tags, done, pinned and hidden state (in memory unless the app passes `SessionMetadataStore.standard()`).
	public let metadata: SessionMetadataStore
	/// Groups sessions by repository for the sidebar tree. It reads the filesystem, so it only runs off the main
	/// actor (`resolveProjects()`); views read `projectKeys` through `project(for:)`.
	public let projects: any ProjectResolving
	/// Resolved projects by cwd (see `project(for:)`).
	public internal(set) var projectKeys: [String: ProjectKey] = [:]
	/// Cwds being resolved right now (one may stay here for good if its read never returns).
	@ObservationIgnored var resolvingProjectPaths: Set<String> = []
	/// The latest `resolveProjects()` run (tests await it).
	@ObservationIgnored var projectResolution: Task<Void, Never>?
	/// The git working copy each repository cwd is in (`GitWorkingCopy.root(containing:)`), resolved off the main actor
	/// right after its project (`Workspace+PendingChanges`).
	var workingCopies: [String: String] = [:] {
		didSet { resolutionCarriers = nil }
	}
	/// Uncommitted changes and unpushed commits by working copy root; missing means unknown (not read yet, or git failed).
	public internal(set) var workingCopyChanges: [String: PendingChanges] = [:]
	/// Working copies waiting for `git status`, and the task reading them (`refreshPendingChanges(_:)`).
	@ObservationIgnored var pendingChangesQueue: Set<String> = []
	@ObservationIgnored var pendingChangesTask: Task<Void, Never>?
	/// Cwds with a turn or background work running at the last status refresh; one leaving re-reads its working copy.
	@ObservationIgnored var workingCwds: Set<String> = []
	/// Shares this node's sessions with the user's other Macs (`Workspace+NodeSharing`); nil in tests and demo mode
	/// unless injected.
	public let nodeLink: NodeLink?
	/// The inspector's per-session usage, computed off the main actor (`Workspace+SessionUsage`).
	@ObservationIgnored let usageCache = SessionUsageCache()
	/// Project identities by repository root, for the node snapshot; resolved off the main actor like `projectKeys`.
	@ObservationIgnored var projectIdentities: [String: ProjectIdentity] = [:]
	@ObservationIgnored var resolvingIdentityRoots: Set<String> = []
	@ObservationIgnored let identityResolver = ProjectIdentityResolver()
	/// This node's projects by identity id, so a remote session groups with the same repository here (`project(for:)`);
	/// only kept while remote sessions are listed (`Workspace+RemoteSessions`).
	var localProjectsByIdentity: [String: ProjectKey] = [:]
	/// Sessions this node is moving or moved to another Mac, from the session guard's moved marks (`Workspace+MovedAway`).
	public internal(set) var movedAway: [String: MovedAway] = [:] {
		didSet { resolutionCarriers = nil }
	}
	/// The installed guard helper is the app's own (`GuardInstaller.isHelperCurrent`); moving a session away needs it.
	public internal(set) var isGuardHelperCurrent = false
	/// Where moving sessions reads and writes, once the app turned moving on (`enableMoves`); nil in demo mode and tests
	/// that don't move.
	@ObservationIgnored var moveFiles: MoveFiles?
	#if os(macOS)
		/// The Codex sessions' feed files other Macs follow, once the app turned them on (`enableCodexFeeds`).
		@ObservationIgnored var codexFeeds: CodexFeeds?
		/// The Review with Codex sheet while it's shown (`CodexReviewSheet`).
		var codexReview: CodexReviewModel?
	#endif
	/// The Move to This Mac sheet (`MoveSessionSheet`) while it's shown.
	public var moveRequest: MoveRequest?
	/// Remote sessions whose composer holds unsent text; Follow Live Sessions doesn't switch away from one (`Workspace+LiveFollow`).
	var unsentDrafts: Set<TranscriptFollowKey> = []
	/// Where each confirmed incoming move installs, by move id (`Workspace+MoveReceiver`).
	@ObservationIgnored var moveDestinations: [UUID: MoveDestination] = [:]
	/// Lists other nodes' copies of this Mac's own sessions (`ShowOwnSessionsFromOtherNodesSetting`).
	@ObservationIgnored var showsOwnSessionsFromOtherNodes = ShowOwnSessionsFromOtherNodesSetting.sharedValue

	public init(store: any SessionStore, codexHistory: (any CodexHistoryReading)? = nil, metadata: SessionMetadataStore = SessionMetadataStore(), projects: any ProjectResolving = RepoResolver(), nodeLink: NodeLink? = nil) {
		self.store = store
		self.codexHistory = codexHistory
		self.metadata = metadata
		self.projects = projects
		self.nodeLink = nodeLink
		nodeLink?.transcriptLocator = { [weak self] follow in self?.followableTranscript(follow.sessionID, formats: follow.formats) }
		nodeLink?.controllableSession = { [weak self] id in self?.controllableSession(id) }
		#if os(macOS)
			nodeLink?.takeOverAvailability = { [weak self] id in self?.remoteTakeOver(id) }
			nodeLink?.takeOverSession = { [weak self] id, prompt, answering in await self?.takeOverForAnotherMac(id, prompt: prompt, answering: answering) ?? .rejected(.notHosted) }
			nodeLink?.questionTakeOver = { [weak self] id in self?.remoteQuestionTakeOver(id) }
			nodeLink?.continuedElsewhere = { [weak self] id in self?.remoteContinuedElsewhere(id) }
			nodeLink?.reloadSession = { [weak self] id in await self?.reloadForAnotherMac(id) ?? .rejected(.upToDate) }
		#endif
	}
}
