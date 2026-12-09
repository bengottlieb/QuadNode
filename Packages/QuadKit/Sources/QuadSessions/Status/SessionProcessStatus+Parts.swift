import Foundation

public extension SessionProcessStatus {
	/// What the main agent (or a subagent) is doing.
	enum CurrentActivity: Sendable, Hashable {
		/// A request was sent and no response block has arrived yet (also after a tool result).
		case requesting(since: Date?)
		/// The newest response block is thinking / text and the turn hasn't ended.
		case thinking(since: Date?)
		case writing(since: Date?)
		/// Tool calls without a result yet, oldest first (several when the model called tools in parallel).
		case tools([ToolActivity])

		public var since: Date? {
			switch self {
			case .requesting(let date), .thinking(let date), .writing(let date): date
			case .tools(let tools): tools.first?.startedAt
			}
		}
	}

	/// A tool call that hasn't returned yet.
	struct ToolActivity: Sendable, Hashable, Identifiable {
		public let id: String
		public var name: String
		/// A short, one-line summary of the input (the command, a file name, a pattern, an agent's description).
		public var summary: String?
		public var startedAt: Date?

		public init(id: String, name: String, summary: String? = nil, startedAt: Date? = nil) {
			self.id = id
			self.name = name
			self.summary = summary
			self.startedAt = startedAt
		}

		/// `Agent` (current CLIs) or `Task` (older ones).
		public var isSubagent: Bool { name == "Agent" || name == "Task" }
	}

	/// A subagent that started and hasn't finished.
	struct SubagentActivity: Sendable, Hashable, Identifiable {
		/// The tool_use id that launched it.
		public let id: String
		public var agentId: String?
		public var description: String?
		public var agentType: String?
		public var isBackground: Bool
		public var startedAt: Date?
		/// The newest entry in its own transcript.
		public var lastActivityAt: Date?
		/// Its own running tool calls.
		public var tools: [ToolActivity] = []

		public init(id: String, agentId: String? = nil, description: String? = nil, agentType: String? = nil, isBackground: Bool = false, startedAt: Date? = nil, lastActivityAt: Date? = nil, tools: [ToolActivity] = []) {
			self.id = id
			self.agentId = agentId
			self.description = description
			self.agentType = agentType
			self.isBackground = isBackground
			self.startedAt = startedAt
			self.lastActivityAt = lastActivityAt
			self.tools = tools
		}
	}

	/// A `run_in_background` shell or agent that hasn't sent its completion notification yet.
	struct BackgroundTask: Sendable, Hashable, Identifiable {
		public enum Kind: String, Sendable, Hashable { case shell, agent }
		/// The CLI's task id (`backgroundTaskId` for shells, the agent id for agents).
		public let id: String
		public var kind: Kind
		public var toolUseId: String?
		public var summary: String?
		public var startedAt: Date?

		public init(id: String, kind: Kind, toolUseId: String? = nil, summary: String? = nil, startedAt: Date? = nil) {
			self.id = id
			self.kind = kind
			self.toolUseId = toolUseId
			self.summary = summary
			self.startedAt = startedAt
		}
	}

	/// An `api_error` row (the CLI retries) or a synthetic error response after the newest real response.
	struct APIErrorState: Sendable, Hashable {
		public var message: String
		public var isRateLimit: Bool
		/// Retry attempt / maximum, while the CLI retries.
		public var retryAttempt: Int?
		public var maxRetries: Int?
		public var at: Date?
		/// When a usage limit resets, if the error's full text says so (`UsageLimitReset`).
		public var resetsAt: Date?

		public init(message: String, isRateLimit: Bool = false, retryAttempt: Int? = nil, maxRetries: Int? = nil, at: Date? = nil, resetsAt: Date? = nil) {
			self.message = message
			self.isRateLimit = isRateLimit
			self.retryAttempt = retryAttempt
			self.maxRetries = maxRetries
			self.at = at
			self.resetsAt = resetsAt
		}
	}
}
