import Foundation

/// The portable part of one session and its live status, as a node publishes it. Leaves out everything meaningless on
/// another Mac: file URLs, pids and owner records, child processes, CPU, take-over and guard state, desktop host ids,
/// and the archived and hidden flags.
public struct NodeSession: Sendable, Hashable, Identifiable {
	/// QuadNode's session key (`SessionSummary.id`).
	public var id: String
	/// The provider's own session id.
	public var rawID: String
	/// `claude`, `codex`, or a provider this version doesn't know.
	public var provider: String
	public var title: String?
	public var lastPrompt: String?
	public var modified: Date
	public var gitBranch: String?
	public var costUSD: Double?
	public var pendingAsk: String?
	public var isAutomation: Bool
	/// The working directory on that node, for display only.
	public var cwd: String?
	/// The `id` of the session it was started from on that node, if any. Optional, so no snapshot version change.
	public var parentID: String?
	/// The `ProjectIdentity.id` of its project (one of the snapshot's `projects`).
	public var project: String

	/// The raw value of the session's phase (`inactive`, `idle`, `inFlight`, …), or a phase this version doesn't know.
	public var phase: String
	public var waitingReason: String?
	public var turnStartedAt: Date?
	public var lastActivityAt: Date?
	public var model: String?
	public var contextTokens: Int?
	/// A short line on what the main agent is doing now ("Thinking…", "Bash: Run tests"); nil between turns.
	public var activity: String?
	public var subagentCount: Int
	public var backgroundTaskCount: Int
	/// The raw value of the owning app (`quadNode`, `desktop`, `terminal`, …); nil when no live process owns it.
	public var ownerApp: String?
	/// Set while the session has been moved to another node (`SessionMove`): that node continues it, this one doesn't.
	public var movedTo: MovedTo?

	public init(id: String, rawID: String, provider: String, modified: Date, project: String, phase: String) {
		self.id = id
		self.rawID = rawID
		self.provider = provider
		self.modified = modified
		self.project = project
		self.phase = phase
		isAutomation = false
		subagentCount = 0
		backgroundTaskCount = 0
	}
}
