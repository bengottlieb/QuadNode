import Foundation
import QuadModels

/// A short, single-line summary of a tool call's input for status displays.
public enum ToolSummary {
	static let maxLength = 60

	public static func summary(name: String, input: JSONValue) -> String? {
		let text: String? = switch name {
		case "Bash": input["description"]?.stringValue ?? input["command"]?.stringValue
		case "Agent", "Task": input["description"]?.stringValue ?? input["subagent_type"]?.stringValue
		case "Read", "Write", "Edit", "MultiEdit", "NotebookEdit": (input["file_path"] ?? input["notebook_path"])?.stringValue.map { URL(filePath: $0).lastPathComponent }
		case "Grep", "Glob": input["pattern"]?.stringValue
		case "WebFetch": input["url"]?.stringValue
		case "WebSearch": input["query"]?.stringValue
		default: input["description"]?.stringValue ?? input["command"]?.stringValue
		}
		return text.flatMap(oneLine)
	}

	public static func oneLine(_ text: String) -> String? {
		let line = text.split(whereSeparator: \.isNewline).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
		guard !line.isEmpty else { return nil }
		return line.count > maxLength ? String(line.prefix(maxLength - 1)) + "…" : line
	}
}
