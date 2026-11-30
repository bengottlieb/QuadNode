import Foundation

/// A complete `assistant` or `user` message in stream-json. Like transcripts, an assistant
/// message carries one content block; blocks of one API response share `message.id`.
public struct StreamChatMessage: Sendable, Hashable, Decodable {
	public let message: APIMessage
	/// Non-nil when the message comes from a subagent: the Task tool_use id that spawned it.
	public let parentToolUseId: String?
	public let sessionId: String?
	public let uuid: String?
	public let timestamp: String?
	/// Assistant only: e.g. `authentication_failed` on a synthetic API-error message.
	public let error: String?
	public let isAPIErrorMessage: Bool
	/// User only: structured tool output (same shapes as `toolUseResult` on disk).
	public let toolUseResult: JSONValue?

	private enum CodingKeys: String, CodingKey {
		case message, uuid, timestamp, error
		case parentToolUseId = "parent_tool_use_id", sessionId = "session_id"
		case isAPIErrorMessage = "is_api_error_message", toolUseResult = "tool_use_result"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		message = try container.decode(APIMessage.self, forKey: .message)
		parentToolUseId = try? container.decode(String.self, forKey: .parentToolUseId)
		sessionId = try? container.decode(String.self, forKey: .sessionId)
		uuid = try? container.decode(String.self, forKey: .uuid)
		timestamp = try? container.decode(String.self, forKey: .timestamp)
		error = try? container.decode(String.self, forKey: .error)
		isAPIErrorMessage = (try? container.decode(Bool.self, forKey: .isAPIErrorMessage)) ?? false
		toolUseResult = try? container.decode(JSONValue.self, forKey: .toolUseResult)
	}
}

/// `result`: end of a turn. `subtype` is `success` or `error_*`; check `isError` too —
/// an auth failure arrives as subtype `success` with `is_error: true`.
public struct StreamResult: Sendable, Hashable, Decodable {
	public let subtype: String
	public let isError: Bool
	public let result: String?
	public let sessionId: String?
	public let durationMs: Int?
	public let numTurns: Int?
	public let totalCostUSD: Double?
	public let stopReason: String?
	public let terminalReason: String?
	public let usage: Usage?
	public let raw: JSONValue

	private enum CodingKeys: String, CodingKey {
		case subtype, result, usage
		case isError = "is_error", sessionId = "session_id", durationMs = "duration_ms", numTurns = "num_turns"
		case totalCostUSD = "total_cost_usd", stopReason = "stop_reason", terminalReason = "terminal_reason"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		subtype = (try? container.decode(String.self, forKey: .subtype)) ?? ""
		isError = (try? container.decode(Bool.self, forKey: .isError)) ?? false
		result = try? container.decode(String.self, forKey: .result)
		sessionId = try? container.decode(String.self, forKey: .sessionId)
		durationMs = try? container.decode(Int.self, forKey: .durationMs)
		numTurns = try? container.decode(Int.self, forKey: .numTurns)
		totalCostUSD = try? container.decode(Double.self, forKey: .totalCostUSD)
		stopReason = try? container.decode(String.self, forKey: .stopReason)
		terminalReason = try? container.decode(String.self, forKey: .terminalReason)
		usage = try? container.decode(Usage.self, forKey: .usage)
		raw = decoder.rawJSON()
	}
}
