import Foundation

/// The body of a `can_use_tool` control request: the CLI asks the host whether a tool call may run.
public struct PermissionRequest: Sendable, Hashable, Decodable {
	public let toolName: String
	public let input: JSONValue
	public let toolUseId: String
	/// Rule updates the CLI suggests for an "always allow" choice; send back via `updatedPermissions`.
	public let permissionSuggestions: [JSONValue]
	public let blockedPath: String?
	/// Human-readable reason for the ask. May contain ANSI escapes; sanitize before display.
	public let decisionReason: String?
	public let title: String?
	public let displayName: String?
	public let description: String?
	/// Set when the tool call comes from a subagent.
	public let agentId: String?
	public let raw: JSONValue

	private enum CodingKeys: String, CodingKey {
		case input, title, description
		case toolName = "tool_name", toolUseId = "tool_use_id", permissionSuggestions = "permission_suggestions"
		case blockedPath = "blocked_path", decisionReason = "decision_reason", displayName = "display_name", agentId = "agent_id"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		toolName = try container.decode(String.self, forKey: .toolName)
		input = (try? container.decode(JSONValue.self, forKey: .input)) ?? .object([:])
		toolUseId = (try? container.decode(String.self, forKey: .toolUseId)) ?? ""
		permissionSuggestions = (try? container.decode([JSONValue].self, forKey: .permissionSuggestions)) ?? []
		blockedPath = try? container.decode(String.self, forKey: .blockedPath)
		decisionReason = try? container.decode(String.self, forKey: .decisionReason)
		title = try? container.decode(String.self, forKey: .title)
		displayName = try? container.decode(String.self, forKey: .displayName)
		description = try? container.decode(String.self, forKey: .description)
		agentId = try? container.decode(String.self, forKey: .agentId)
		raw = decoder.rawJSON()
	}

	/// The tool-specific view of `input` (Edit/Write diff, Bash command, ...).
	public var payload: ToolPayload { ToolPayload(toolName: toolName, input: input) }
}

/// The host's answer to a `PermissionRequest`.
public enum PermissionDecision: Sendable, Hashable {
	/// Allow; `updatedInput` replaces the tool input. Pass the original input when unchanged:
	/// the 2.1.x schema makes it optional, but older CLIs required it. `updatedPermissions` holds the
	/// chosen `permission_suggestions` entries ("always allow"): `addRules {rules:[{toolName, ruleContent?}],
	/// behavior, destination}`, `setMode {mode, destination}`, ...; destinations are `userSettings`,
	/// `projectSettings`, `localSettings`, `session` or `cliArg`.
	case allow(updatedInput: JSONValue?, updatedPermissions: [JSONValue] = [])
	/// Deny; `message` is returned to the model. `interrupt` also stops the turn.
	case deny(message: String, interrupt: Bool = false)
}

extension PermissionDecision: Encodable {
	private enum CodingKeys: String, CodingKey {
		case behavior, updatedInput, updatedPermissions, message, interrupt
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		switch self {
		case .allow(let updatedInput, let updatedPermissions):
			try container.encode("allow", forKey: .behavior)
			try container.encodeIfPresent(updatedInput, forKey: .updatedInput)
			if !updatedPermissions.isEmpty { try container.encode(updatedPermissions, forKey: .updatedPermissions) }
		case .deny(let message, let interrupt):
			try container.encode("deny", forKey: .behavior)
			try container.encode(message, forKey: .message)
			if interrupt { try container.encode(true, forKey: .interrupt) }
		}
	}
}
