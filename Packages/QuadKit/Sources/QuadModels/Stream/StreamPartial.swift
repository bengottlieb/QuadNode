import Foundation

/// `stream_event`: a raw Messages API streaming event wrapped by the CLI.
public struct StreamPartial: Sendable, Hashable, Decodable {
	public let event: PartialEvent
	public let parentToolUseId: String?
	public let sessionId: String?
	public let uuid: String?

	private enum CodingKeys: String, CodingKey {
		case event, uuid
		case parentToolUseId = "parent_tool_use_id", sessionId = "session_id"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		event = try container.decode(PartialEvent.self, forKey: .event)
		parentToolUseId = try? container.decode(String.self, forKey: .parentToolUseId)
		sessionId = try? container.decode(String.self, forKey: .sessionId)
		uuid = try? container.decode(String.self, forKey: .uuid)
	}
}

public enum PartialEvent: Sendable, Hashable {
	case messageStart(APIMessage)
	case contentBlockStart(index: Int, block: ContentBlock)
	case contentBlockDelta(index: Int, delta: PartialDelta)
	case contentBlockStop(index: Int)
	case messageDelta(stopReason: String?, usage: Usage?)
	case messageStop
	case unknown(type: String, raw: JSONValue)
}

public enum PartialDelta: Sendable, Hashable {
	case text(String)
	case thinking(String)
	case signature(String)
	/// A fragment of a tool_use input; concatenate fragments and parse at `content_block_stop`.
	case inputJSON(String)
	case unknown(type: String, raw: JSONValue)
}

extension PartialEvent: Decodable {
	private enum Keys: String, CodingKey {
		case type, message, index, delta, usage
		case contentBlock = "content_block"
	}

	private enum DeltaKeys: String, CodingKey {
		case stopReason = "stop_reason"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		let type = (try? container.decode(String.self, forKey: .type)) ?? ""
		let index = (try? container.decode(Int.self, forKey: .index)) ?? 0
		switch type {
		case "message_start":
			self = .messageStart(try container.decode(APIMessage.self, forKey: .message))
		case "content_block_start":
			self = .contentBlockStart(index: index, block: try container.decode(ContentBlock.self, forKey: .contentBlock))
		case "content_block_delta":
			self = .contentBlockDelta(index: index, delta: try container.decode(PartialDelta.self, forKey: .delta))
		case "content_block_stop":
			self = .contentBlockStop(index: index)
		case "message_delta":
			let delta = try? container.nestedContainer(keyedBy: DeltaKeys.self, forKey: .delta)
			let stopReason = try? delta?.decode(String.self, forKey: .stopReason)
			self = .messageDelta(stopReason: stopReason, usage: try? container.decode(Usage.self, forKey: .usage))
		case "message_stop":
			self = .messageStop
		default:
			self = .unknown(type: type, raw: decoder.rawJSON())
		}
	}
}

extension PartialDelta: Decodable {
	private enum Keys: String, CodingKey {
		case type, text, thinking, signature
		case partialJSON = "partial_json"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		let type = (try? container.decode(String.self, forKey: .type)) ?? ""
		func string(_ key: Keys) -> String { (try? container.decode(String.self, forKey: key)) ?? "" }
		switch type {
		case "text_delta": self = .text(string(.text))
		case "thinking_delta": self = .thinking(string(.thinking))
		case "signature_delta": self = .signature(string(.signature))
		case "input_json_delta": self = .inputJSON(string(.partialJSON))
		default: self = .unknown(type: type, raw: decoder.rawJSON())
		}
	}
}
