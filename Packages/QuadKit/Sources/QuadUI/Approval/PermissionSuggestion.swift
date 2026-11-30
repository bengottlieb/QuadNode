import Foundation
import QuadModels

/// One "always allow" option from a request's `permission_suggestions`, described in plain words.
/// Sent back in `updatedPermissions` when chosen, with compound Bash rules split (see `json`).
struct PermissionSuggestion: Identifiable, Hashable {
	/// As the CLI suggested it.
	let suggested: JSONValue
	let id: Int

	init(json: JSONValue, id: Int) {
		self.suggested = json
		self.id = id
	}

	/// What we send: an `addRules` whose Bash rule is a compound command (`touch x && ls -l x`) gets one
	/// rule per subcommand, because the CLI checks each subcommand on its own and never matches the whole.
	var json: JSONValue {
		guard suggested["type"]?.stringValue == "addRules", let rules = suggested["rules"]?.arrayValue, case .object(var object) = suggested else { return suggested }
		var seen = Set<JSONValue>()
		object["rules"] = .array(rules.flatMap(Self.split).filter { seen.insert($0).inserted })
		return .object(object)
	}

	private static func split(_ rule: JSONValue) -> [JSONValue] {
		guard rule["toolName"]?.stringValue == "Bash", let content = rule["ruleContent"]?.stringValue else { return [rule] }
		let parts = BashCommandSplit.subcommands(content)
		guard parts.count > 1 else { return [rule] }
		return parts.map { .object(["toolName": .string("Bash"), "ruleContent": .string($0)]) }
	}

	/// The title for a menu item: code spans become quoted text.
	var plainTitle: String {
		title.replacing(/`([^`]*)`/) { "“\($0.1)”" }
	}

	var title: String {
		let json = json
		let destination = Self.scope(json["destination"]?.stringValue)
		switch json["type"]?.stringValue {
		case "addRules":
			let rules = (json["rules"]?.arrayValue ?? []).map(Self.rule).formatted(.list(type: .and))
			let verb = json["behavior"]?.stringValue == "deny" ? "Always deny" : "Always allow"
			return "\(verb) \(rules) \(destination)"
		case "setMode":
			return "\(Self.mode(json["mode"]?.stringValue)) \(destination)"
		case "addDirectories":
			let directories = (json["directories"]?.arrayValue ?? []).compactMap(\.stringValue).map(ToolDisplay.abbreviate)
			return "Allow access to \(directories.joined(separator: ", ")) \(destination)"
		default:
			return "Apply “\(json["type"]?.stringValue ?? "rule")” \(destination)"
		}
	}

	/// `Bash` + `git push *` → `git push *`; other tools → `Tool(content)` or just `Tool`.
	static func rule(_ rule: JSONValue) -> String {
		let tool = rule["toolName"]?.stringValue ?? "tool"
		guard let content = rule["ruleContent"]?.stringValue, !content.isEmpty else { return "`\(tool)`" }
		return tool == "Bash" ? "`\(content)`" : "`\(tool)(\(content))`"
	}

	static func mode(_ mode: String?) -> String {
		switch mode {
		case "acceptEdits": "Auto-accept edits"
		case "plan": "Switch to plan mode"
		case "bypassPermissions": "Allow every tool"
		case "default": "Ask for every tool"
		default: "Use \(mode ?? "another") mode"
		}
	}

	static func scope(_ destination: String?) -> String {
		switch destination {
		case "session", "cliArg": "this session"
		case "localSettings": "in this project (just you)"
		case "projectSettings": "in this project (shared)"
		case "userSettings": "in all projects"
		default: ""
		}
	}
}

extension PermissionRequest {
	var suggestions: [PermissionSuggestion] {
		permissionSuggestions.enumerated().map { PermissionSuggestion(json: $1, id: $0) }
	}
}
