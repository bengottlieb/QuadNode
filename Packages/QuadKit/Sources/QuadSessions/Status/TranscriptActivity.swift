import Foundation
import QuadModels

/// What a transcript's tail says about the running turn, folded entry by entry in file order so the monitor can
/// feed it only the lines appended since its last read. Subagent transcripts are folded with the same type.
/// docs/protocol.md, "Session status signals".
public struct TranscriptActivity: Sendable, Hashable {
	/// The newest main-agent event, which decides the current activity.
	public enum Event: Sendable, Hashable {
		/// A typed prompt, a task notification or a tool result: the next model request is under way.
		case requesting
		case thinking
		case writing
		case toolCall
		/// `stop_hook_summary` / `turn_duration`: the turn ended.
		case turnEnded
	}

	/// Tool calls without a result, oldest first.
	public internal(set) var openTools: [SessionProcessStatus.ToolActivity] = []
	/// Background shells/agents launched and not yet reported finished, oldest first.
	public internal(set) var backgroundTasks: [SessionProcessStatus.BackgroundTask] = []
	public internal(set) var lastEvent: Event?
	public internal(set) var lastEventAt: Date?
	public internal(set) var turnStartedAt: Date?
	/// The newest timestamp on any chained entry.
	public internal(set) var lastEntryAt: Date?
	public internal(set) var model: String?
	public internal(set) var contextTokens: Int?
	public internal(set) var costUSD: Double?
	public internal(set) var lastCompactionAt: Date?
	public internal(set) var apiError: SessionProcessStatus.APIErrorState?
	/// The agent's task list; nil until a call that sets the whole list was seen (`SessionTaskList`).
	public internal(set) var taskList: SessionTaskList?
	/// Folding a subagent's own transcript, whose entries are all `isSidechain: true`.
	public let isSubagent: Bool

	public init(isSubagent: Bool = false) {
		self.isSubagent = isSubagent
	}

	public mutating func absorb(_ entries: [TranscriptEntry]) {
		entries.forEach { absorb($0) }
	}

	public mutating func absorb(_ entry: TranscriptEntry) {
		let date = entry.envelope?.date
		if let date, entry.envelope?.uuid != nil { lastEntryAt = max(lastEntryAt ?? date, date) }
		switch entry {
		case .assistant(let message) where isSubagent || message.envelope.isSidechain != true:
			absorbAssistant(message, at: date)
		case .user(let message) where isSubagent || message.envelope.isSidechain != true:
			absorbUser(message, at: date)
		case .system(let system):
			absorbSystem(system, at: date)
		case .unknown(let unknown) where unknown.type == "cost-state":
			costUSD = unknown.raw["totalCostUSD"]?.doubleValue ?? costUSD
		case .unknown(let unknown) where unknown.type == "queue-operation":
			if let content = unknown.raw["content"]?.stringValue { absorbNotification(content) }
		default:
			break
		}
	}

	/// The current activity this tail implies; nil once the turn ended.
	public var current: SessionProcessStatus.CurrentActivity? {
		if !openTools.isEmpty { return .tools(openTools) }
		switch lastEvent {
		case .requesting: return .requesting(since: lastEventAt)
		case .thinking: return .thinking(since: lastEventAt)
		case .writing: return .writing(since: lastEventAt)
		case .toolCall, .turnEnded, nil: return nil
		}
	}

	mutating func note(_ event: Event, at date: Date?) {
		lastEvent = event
		lastEventAt = date ?? lastEventAt
	}

	/// A new turn: whatever was left open by the previous one (an interrupted tool) is over.
	mutating func startTurn(at date: Date?) {
		openTools.removeAll()
		apiError = nil
		turnStartedAt = date ?? turnStartedAt
		note(.requesting, at: date)
	}
}
