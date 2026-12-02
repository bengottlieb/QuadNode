import Foundation
import QuadModels

/// One displayed row of a transcript: built from transcript history or folded from a live stream.
/// Tool calls and their results are merged into a single `ToolCall` row.
public struct TranscriptRow: Sendable, Hashable, Identifiable {
	public let id: String
	public var kind: Kind
	/// Belongs to a subagent (sidechain / non-nil `parent_tool_use_id`).
	public var isSidechain: Bool
	/// When it happened: the entry's timestamp from history, the arrival time from a live stream.
	public var date: Date?

	public enum Kind: Sendable, Hashable {
		case user(String)
		/// A prompt sent while a turn ran, absorbed into it: shown as the user's, but doesn't start a turn.
		case queuedPrompt(String)
		/// A prompt made only of images; starts a turn like `user`.
		case userImage(PromptImage)
		/// A slash or `!` command, its output, a background task's notification, a host note: one line, expandable.
		case event(TranscriptEvent)
		case assistant(String, isStreaming: Bool)
		/// Empty text means the thinking was redacted.
		case thinking(String, isStreaming: Bool)
		case tool(ToolCall)
		case notice(String)
		/// The CLI's summary of compacted history: a collapsed notice, expandable to the text.
		case compactSummary(String)
		case turnEnd(TurnSummary)
		case error(String)
	}

	public init(id: String, kind: Kind, isSidechain: Bool = false, date: Date? = nil) {
		self.id = id
		self.kind = kind
		self.isSidechain = isSidechain
		self.date = date
	}

	public var isStreaming: Bool {
		switch kind {
		case .assistant(_, let streaming), .thinking(_, let streaming): streaming
		case .tool(let call): call.isStreaming
		default: false
		}
	}
}

/// A tool_use together with its tool_result, once it arrives.
public struct ToolCall: Sendable, Hashable {
	public let id: String
	public var name: String
	public var input: JSONValue
	public var result: ToolResult?
	/// The input JSON is still streaming in.
	public var isStreaming: Bool
	/// When the result arrived.
	public var finishedAt: Date?

	public init(id: String, name: String, input: JSONValue, result: ToolResult? = nil, isStreaming: Bool = false, finishedAt: Date? = nil) {
		self.id = id
		self.name = name
		self.input = input
		self.result = result
		self.isStreaming = isStreaming
		self.finishedAt = finishedAt
	}

	public var payload: ToolPayload { ToolPayload(toolName: name, input: input) }
	public var isError: Bool { result?.isError ?? false }
}

/// The footnote after a turn: cost, duration, tokens, and whether it failed. All numbers are for this
/// turn: the CLI's `usage` is per turn, while `total_cost_usd` is cumulative for the process (the fold
/// subtracts the previous total).
public struct TurnSummary: Sendable, Hashable {
	public let isError: Bool
	/// The result text; shown when the turn failed.
	public let message: String?
	public let durationMs: Int?
	public let costUSD: Double?
	public let inputTokens: Int?
	public let outputTokens: Int?
	public let cacheReadTokens: Int?
	public let cacheWriteTokens: Int?

	public init(isError: Bool, message: String? = nil, durationMs: Int? = nil, costUSD: Double? = nil, inputTokens: Int? = nil, outputTokens: Int? = nil, cacheReadTokens: Int? = nil, cacheWriteTokens: Int? = nil) {
		self.isError = isError
		self.message = message
		self.durationMs = durationMs
		self.costUSD = costUSD
		self.inputTokens = inputTokens
		self.outputTokens = outputTokens
		self.cacheReadTokens = cacheReadTokens
		self.cacheWriteTokens = cacheWriteTokens
	}

	/// `costUSD` is this turn's share of the process's cumulative `total_cost_usd`.
	init(_ result: StreamResult, costUSD: Double?) {
		let usage = result.usage
		self.init(isError: result.isError || result.subtype != "success", message: result.result, durationMs: result.durationMs, costUSD: costUSD, inputTokens: usage?.inputTokens, outputTokens: usage?.outputTokens, cacheReadTokens: usage?.cacheReadInputTokens, cacheWriteTokens: usage?.cacheCreationInputTokens)
	}
}
