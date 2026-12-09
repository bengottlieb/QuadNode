import Foundation

/// One line the host writes to the CLI's stdin (`--input-format stream-json`).
/// Encode with `JSONLines.encode(_:)` to get the newline-terminated bytes.
public enum StdinMessage: Sendable, Hashable {
	/// A prompt submitted by the person using the host's composer.
	case userText(String)
	/// A request from the host to the CLI.
	case controlRequest(requestId: String, OutgoingControlRequest)
	/// Answer to a `can_use_tool` request.
	case permissionResponse(requestId: String, decision: PermissionDecision)
	/// Error answer to a CLI request we don't handle.
	case errorResponse(requestId: String, message: String)
}

/// Control requests the host sends. Neither is required before a user turn (verified on 2.1.301):
/// `initialize` only matters for hooks/SDK MCP servers and returns commands, models and account info; it also turns on
/// `prompt_suggestion` messages (`promptSuggestions`; an older CLI ignores the field).
public enum OutgoingControlRequest: Sendable, Hashable {
	case initialize
	case interrupt
}

extension StdinMessage: Encodable {
	private enum Keys: String, CodingKey {
		case type, message, request, response, origin
		case requestId = "request_id"
	}

	private enum ResponseKeys: String, CodingKey {
		case subtype, response, error
		case requestId = "request_id"
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: Keys.self)
		switch self {
		case .userText(let text):
			try container.encode("user", forKey: .type)
			try container.encode(["role": "user", "content": text], forKey: .message)
			try container.encode(["kind": "human"], forKey: .origin)
		case .controlRequest(let requestId, let request):
			try container.encode("control_request", forKey: .type)
			try container.encode(requestId, forKey: .requestId)
			try container.encode(request, forKey: .request)
		case .permissionResponse(let requestId, let decision):
			try container.encode("control_response", forKey: .type)
			var response = container.nestedContainer(keyedBy: ResponseKeys.self, forKey: .response)
			try response.encode("success", forKey: .subtype)
			try response.encode(requestId, forKey: .requestId)
			try response.encode(decision, forKey: .response)
		case .errorResponse(let requestId, let message):
			try container.encode("control_response", forKey: .type)
			var response = container.nestedContainer(keyedBy: ResponseKeys.self, forKey: .response)
			try response.encode("error", forKey: .subtype)
			try response.encode(requestId, forKey: .requestId)
			try response.encode(message, forKey: .error)
		}
	}
}

extension OutgoingControlRequest: Encodable {
	private enum Keys: String, CodingKey {
		case subtype, promptSuggestions
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: Keys.self)
		switch self {
		case .initialize:
			try container.encode("initialize", forKey: .subtype)
			try container.encode(true, forKey: .promptSuggestions)
		case .interrupt: try container.encode("interrupt", forKey: .subtype)
		}
	}
}
