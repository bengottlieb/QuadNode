import Foundation

/// `control_request` sent BY the CLI (stdout) that the host must answer with a `control_response`.
public struct ControlRequest: Sendable, Hashable, Decodable {
	public let requestId: String
	public let body: Body

	public enum Body: Sendable, Hashable {
		case canUseTool(PermissionRequest)
		/// Any other subtype (hook_callback, mcp_message, request_user_dialog, ...). Reply with an error response.
		case unknown(subtype: String, raw: JSONValue)
	}

	private enum CodingKeys: String, CodingKey {
		case requestId = "request_id", request
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		requestId = try container.decode(String.self, forKey: .requestId)
		let raw = (try? container.decode(JSONValue.self, forKey: .request)) ?? .null
		let subtype = raw["subtype"]?.stringValue ?? ""
		if subtype == "can_use_tool", let request = try? container.decode(PermissionRequest.self, forKey: .request) {
			body = .canUseTool(request)
		} else {
			body = .unknown(subtype: subtype, raw: raw)
		}
	}
}

/// `control_response` sent BY the CLI, answering a request we sent (initialize, interrupt, ...).
public struct ControlResponse: Sendable, Hashable, Decodable {
	public let requestId: String
	public let isSuccess: Bool
	/// Payload on success (e.g. initialize returns commands, models, account, pid, ...).
	public let payload: JSONValue?
	/// Message on error, e.g. `Unsupported control request subtype: foo`.
	public let error: String?

	private enum CodingKeys: String, CodingKey {
		case response
	}

	private enum ResponseKeys: String, CodingKey {
		case subtype, error, response
		case requestId = "request_id"
	}

	public init(from decoder: Decoder) throws {
		let outer = try decoder.container(keyedBy: CodingKeys.self)
		let container = try outer.nestedContainer(keyedBy: ResponseKeys.self, forKey: .response)
		requestId = try container.decode(String.self, forKey: .requestId)
		isSuccess = (try? container.decode(String.self, forKey: .subtype)) == "success"
		payload = try? container.decode(JSONValue.self, forKey: .response)
		error = try? container.decode(String.self, forKey: .error)
	}
}
