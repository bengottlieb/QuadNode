import Foundation

/// A `user` or `assistant` transcript entry. Assistant entries hold ONE content block each;
/// consecutive entries sharing `message.id` belong to the same API response.
public struct TranscriptMessage: Sendable, Hashable, Decodable {
	public let envelope: TranscriptEnvelope
	public let message: APIMessage
	/// Structured tool output on user entries carrying a tool_result (shape varies per tool).
	public let toolUseResult: JSONValue?
	public let requestId: String?
	/// Provenance of a user turn, when recorded by the CLI or its host.
	public let turnOrigin: String?
	public let promptSource: String?
	public let origin: JSONValue?
	public let clientPlatform: String?
	/// On tool_result user entries: the assistant entry that issued the tool call.
	public let sourceToolAssistantUUID: String?
	/// On synthetic assistant entries (`model: "<synthetic>"`) standing in for a failed request: the error code
	/// (e.g. `server_error`, `rate_limit`, `authentication_failed`).
	public let error: String?
	/// On user entries: the permission mode the CLI ran the turn in (`default`, `auto`, `plan`, ...). See `lastPermissionMode`.
	public let permissionMode: String?

	private enum Keys: String, CodingKey {
		case message, toolUseResult, requestId, sourceToolAssistantUUID, error, turnOrigin, promptSource, origin, clientPlatform, permissionMode
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		envelope = try TranscriptEnvelope(from: decoder)
		message = try container.decode(APIMessage.self, forKey: .message)
		toolUseResult = try? container.decode(JSONValue.self, forKey: .toolUseResult)
		requestId = try? container.decode(String.self, forKey: .requestId)
		turnOrigin = try? container.decode(String.self, forKey: .turnOrigin)
		promptSource = try? container.decode(String.self, forKey: .promptSource)
		origin = try? container.decodeIfPresent(JSONValue.self, forKey: .origin)
		clientPlatform = try? container.decode(String.self, forKey: .clientPlatform)
		sourceToolAssistantUUID = try? container.decode(String.self, forKey: .sourceToolAssistantUUID)
		error = try? container.decode(String.self, forKey: .error)
		permissionMode = try? container.decode(String.self, forKey: .permissionMode)
	}
}

/// A `system` entry: `compact_boundary`, `stop_hook_summary`, `api_error`, `informational`, `local_command`, ...
public struct TranscriptSystemEntry: Sendable, Hashable, Decodable {
	public let envelope: TranscriptEnvelope
	public let subtype: String
	public let content: String?
	public let level: String?
	public let raw: JSONValue

	private enum Keys: String, CodingKey {
		case subtype, content, level
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		envelope = try TranscriptEnvelope(from: decoder)
		subtype = (try? container.decode(String.self, forKey: .subtype)) ?? ""
		content = try? container.decode(String.self, forKey: .content)
		level = try? container.decode(String.self, forKey: .level)
		raw = decoder.rawJSON()
	}
}

/// An `attachment` entry: injected context (dates, reminders, hook output, edited files, ...).
/// Attachments are part of the uuid chain, so walkers must step through them.
public struct TranscriptAttachment: Sendable, Hashable, Decodable {
	public let envelope: TranscriptEnvelope
	/// `attachment.type`, e.g. `date`, `edited_text_file`, `hook_additional_context`.
	public let kind: String
	public let attachment: JSONValue

	private enum Keys: String, CodingKey {
		case attachment
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		envelope = try TranscriptEnvelope(from: decoder)
		attachment = (try? container.decode(JSONValue.self, forKey: .attachment)) ?? .null
		kind = attachment["type"]?.stringValue ?? ""
	}
}

/// Any other entry type (queue-operation, file-history-snapshot, mode, api-request, ...), kept raw.
public struct TranscriptUnknownEntry: Sendable, Hashable {
	public let type: String
	public let envelope: TranscriptEnvelope?
	public let raw: JSONValue
}
