import Foundation

/// `system`/`init`: emitted at the start of each turn.
public struct SystemInit: Sendable, Hashable, Decodable {
	public let sessionId: String
	public let cwd: String?
	public let model: String?
	public let tools: [String]
	public let permissionMode: String?
	public let apiKeySource: String?
	public let cliVersion: String?
	public let slashCommands: [String]

	private enum CodingKeys: String, CodingKey {
		case sessionId = "session_id", cwd, model, tools, permissionMode, apiKeySource
		case cliVersion = "claude_code_version", slashCommands = "slash_commands"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		sessionId = try container.decode(String.self, forKey: .sessionId)
		cwd = try? container.decode(String.self, forKey: .cwd)
		model = try? container.decode(String.self, forKey: .model)
		tools = (try? container.decode([String].self, forKey: .tools)) ?? []
		permissionMode = try? container.decode(String.self, forKey: .permissionMode)
		apiKeySource = try? container.decode(String.self, forKey: .apiKeySource)
		cliVersion = try? container.decode(String.self, forKey: .cliVersion)
		slashCommands = (try? container.decode([String].self, forKey: .slashCommands)) ?? []
	}
}

/// Any non-init `system` message, kept raw.
public struct SystemNotice: Sendable, Hashable, Decodable {
	public let subtype: String
	public let sessionId: String?
	public let raw: JSONValue

	private enum CodingKeys: String, CodingKey {
		case subtype, sessionId = "session_id"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		subtype = (try? container.decode(String.self, forKey: .subtype)) ?? ""
		sessionId = try? container.decode(String.self, forKey: .sessionId)
		raw = decoder.rawJSON()
	}
}
