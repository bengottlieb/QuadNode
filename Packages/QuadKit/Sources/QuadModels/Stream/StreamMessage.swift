import Foundation

/// One line the CLI writes to stdout in `--output-format stream-json --verbose` mode.
/// Decoding never throws for a JSON object: unknown types become `.unknown` with the raw JSON kept.
public enum StreamMessage: Sendable, Hashable {
	case systemInit(SystemInit)
	/// Any other `system` subtype: `status`, `hook_started`, `hook_response`, `permission_denied`, ...
	case system(SystemNotice)
	case assistant(StreamChatMessage)
	case user(StreamChatMessage)
	/// `stream_event` (only with `--include-partial-messages`).
	case partial(StreamPartial)
	case result(StreamResult)
	case controlRequest(ControlRequest)
	case controlResponse(ControlResponse)
	/// The CLI withdrew one of its own pending requests (e.g. a can_use_tool after an interrupt).
	case controlCancelRequest(requestId: String)
	case keepAlive
	/// `prompt_suggestion`: the predicted next prompt, after a turn's `result`, when `initialize` asked for suggestions.
	case promptSuggestion(String)
	case unknown(type: String, raw: JSONValue)
}

extension StreamMessage: Decodable {
	private enum Keys: String, CodingKey {
		case requestId = "request_id"
		case suggestion
	}

	public init(from decoder: Decoder) throws {
		let type = decoder.peekString("type") ?? ""
		let subtype = decoder.peekString("subtype")
		if let message = try? Self.decodeKnown(type: type, subtype: subtype, from: decoder) {
			self = message
		} else {
			self = .unknown(type: type, raw: decoder.rawJSON())
		}
	}

	private static func decodeKnown(type: String, subtype: String?, from decoder: Decoder) throws -> StreamMessage? {
		switch type {
		case "system" where subtype == "init": .systemInit(try SystemInit(from: decoder))
		case "system": .system(try SystemNotice(from: decoder))
		case "assistant": .assistant(try StreamChatMessage(from: decoder))
		case "user": .user(try StreamChatMessage(from: decoder))
		case "stream_event": .partial(try StreamPartial(from: decoder))
		case "result": .result(try StreamResult(from: decoder))
		case "control_request": .controlRequest(try ControlRequest(from: decoder))
		case "control_response": .controlResponse(try ControlResponse(from: decoder))
		case "control_cancel_request": .controlCancelRequest(requestId: try decoder.container(keyedBy: Keys.self).decode(String.self, forKey: .requestId))
		case "keep_alive": .keepAlive
		case "prompt_suggestion": try promptSuggestion(from: decoder)
		default: nil
		}
	}

	/// A suggestion with no text (or only spaces) isn't one.
	private static func promptSuggestion(from decoder: Decoder) throws -> StreamMessage? {
		let text = try decoder.container(keyedBy: Keys.self).decode(String.self, forKey: .suggestion).trimmingCharacters(in: .whitespacesAndNewlines)
		return text.isEmpty ? nil : .promptSuggestion(text)
	}
}
