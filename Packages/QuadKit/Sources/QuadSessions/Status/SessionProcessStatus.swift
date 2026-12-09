import Foundation

/// A detailed, display-ready status of one session's process, the same for sessions owned by other apps
/// (built by `SessionStatusMonitor` from the live registry, the transcript tail, subagent files and the process tree)
/// and for QuadNode's own hosted sessions. docs/protocol.md, "Session status signals".
public struct SessionProcessStatus: Sendable, Hashable {
	public var phase: SessionPhase
	/// The live process; nil when no live process owns the session (also for a stale record, see `staleOwner`).
	public var owner: Owner?
	/// A registry record whose process is gone (phase `.stale`).
	public var staleOwner: Owner?
	/// Other live processes that have the same session open (e.g. a terminal and a hosted session); see `openApps`.
	public var otherOwners: [Owner] = []
	/// Why the session waits on the user (e.g. `permission prompt`, the ask's text), while `.waitingForYou`.
	public var waitingReason: String?
	/// When the current (or last) turn started: the last typed prompt or task notification.
	public var turnStartedAt: Date?
	/// When it started waiting for you, when the status's source knows it exactly (a hosted session's oldest pending
	/// approval or refused prompt); `waitingSince` prefers it.
	public var waitingStartedAt: Date?
	/// The newest write to the transcript or a running subagent's transcript.
	public var lastActivityAt: Date?
	/// What the main agent is doing right now; nil between turns.
	public var current: CurrentActivity?
	/// Subagents started and not finished yet (foreground and background).
	public var subagents: [SubagentActivity] = []
	/// Background shells and agents started with `run_in_background` and not finished yet.
	public var backgroundTasks: [BackgroundTask] = []
	/// The owner's child processes (tool commands, MCP/LSP servers); empty when not inspected.
	public var processes: [ChildProcess] = []
	/// CPU use of the owner process since the previous refresh, in percent of one core.
	public var cpuPercent: Double?
	public var model: String?
	public var costUSD: Double?
	/// Input tokens of the newest model response (prompt + cache): roughly the context in use.
	public var contextTokens: Int?
	/// The newest compaction in the tail, if any.
	public var lastCompactionAt: Date?
	/// An API error or retry after the newest model response.
	public var apiError: APIErrorState?
	/// The agent's task list as the transcript tail shows it; nil when none was seen.
	public var taskList: SessionTaskList?
	/// Safe to take over: a live owner that isn't QuadNode has been idle for `SessionStatusRules.quietPeriod`, with no tool,
	/// subagent, background task or tool command running and no pending question. See `SessionStatusRules.canTakeOver`.
	public var canTakeOver = false

	public init(phase: SessionPhase, owner: Owner? = nil) {
		self.phase = phase
		self.owner = owner
	}

	/// Tool commands (not servers) running under the owner.
	public var runningCommands: [ChildProcess] { processes.filter { $0.kind == .command } }
	/// How long the current turn has been running.
	public func turnDuration(now: Date = .now) -> TimeInterval? {
		guard phase == .inFlight, let turnStartedAt else { return nil }
		return now.timeIntervalSince(turnStartedAt)
	}
}

public extension SessionProcessStatus {
	/// The app owning the live process.
	enum App: String, Sendable, Hashable {
		case quadNode, desktop, terminal, vscode, sdk, background, unknown

		public var displayName: String {
			switch self {
			case .quadNode: "QuadNode"
			case .desktop: "Desktop app"
			case .terminal: "Terminal"
			case .vscode: "VS Code"
			case .sdk: "SDK"
			case .background: "Background job"
			case .unknown: "Another app"
			}
		}

		/// From the registry's `kind` and `entrypoint` (the CLI's own grouping); QuadNode's hosted sessions are recognised by pid.
		public init(kind: String?, entrypoint: String?) {
			if let kind, kind != "interactive" { self = .background; return }
			switch entrypoint ?? "" {
			case "claude-desktop", "claude-desktop-3p", "local-agent": self = .desktop
			case "claude-vscode": self = .vscode
			case "cli": self = .terminal
			case let value where value.hasPrefix("sdk"): self = .sdk
			default: self = .unknown
			}
		}
	}

	struct Owner: Sendable, Hashable {
		public var app: App
		/// nil for a hosted session whose process hasn't registered yet.
		public var pid: Int32?
		public var version: String?
		public var isRemoteControlled: Bool
		/// The registry's raw `status` and `waitingFor`, and when `status` last changed.
		public var status: String?
		public var waitingFor: String?
		public var statusSince: Date?
		/// The session guard has a record for this session written by this process, so it would refuse a prompt after
		/// another app's turns (a process without one, e.g. started before the guard was installed, isn't protected until
		/// its next prompt); nil when not checked. Set by QuadUI from the guard's state.
		public var isGuarded: Bool?

		public init(app: App, pid: Int32?, version: String? = nil, isRemoteControlled: Bool = false, status: String? = nil, waitingFor: String? = nil, statusSince: Date? = nil, isGuarded: Bool? = nil) {
			self.app = app
			self.pid = pid
			self.version = version
			self.isRemoteControlled = isRemoteControlled
			self.status = status
			self.waitingFor = waitingFor
			self.statusSince = statusSince
			self.isGuarded = isGuarded
		}
	}
}
