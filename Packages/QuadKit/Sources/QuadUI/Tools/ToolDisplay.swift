import Foundation
import QuadModels

/// Short, human-readable descriptions of tool inputs for card headers and approvals.
enum ToolDisplay {
	/// One line describing what the tool acts on: the Bash command, the file path, a pattern, ...
	static func summary(name: String, input: JSONValue) -> String {
		switch ToolPayload(toolName: name, input: input) {
		case .bash(let bash): return firstLine(bash.command)
		case .edit(let edit): return abbreviate(edit.filePath)
		case .multiEdit(let path, _), .write(let path, _): return abbreviate(path)
		case .other: break
		}
		for key in ["file_path", "path", "pattern", "url", "query", "description", "prompt"] {
			if let value = input[key]?.stringValue, !value.isEmpty {
				return key.hasSuffix("path") ? abbreviate(value) : firstLine(value)
			}
		}
		return ""
	}

	static func systemImage(for name: String) -> String {
		switch name {
		case "Bash": "terminal"
		case "Edit", "MultiEdit": "pencil"
		case "Write": "square.and.pencil"
		case "Read": "doc.text"
		case "Grep", "Glob": "magnifyingglass"
		case "WebFetch", "WebSearch": "globe"
		case "Task", "Agent": "person.2"
		default: "wrench.and.screwdriver"
		}
	}

	/// The path with the home folder shown as `~`.
	static func abbreviate(_ path: String) -> String {
		let home = FileManager.default.homeDirectoryForCurrentUser.path(percentEncoded: false)
		let trimmedHome = home.hasSuffix("/") ? String(home.dropLast()) : home
		return path.hasPrefix(trimmedHome + "/") ? "~" + path.dropFirst(trimmedHome.count) : path
	}

	static func firstLine(_ text: String) -> String {
		let line = text.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? text
		return line.count < text.count ? line + " …" : line
	}
}

extension JSONValue {
	/// Indented JSON with sorted keys, for showing raw tool input.
	var prettyString: String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
		guard let data = try? encoder.encode(self) else { return "" }
		return String(decoding: data, as: UTF8.self)
	}
}

extension ToolCall {
	/// The diff to show for Edit/MultiEdit/Write, one per edited region.
	var diffs: [FileDiff] {
		switch payload {
		case .edit(let edit):
			[FileDiff(path: edit.filePath, diff: edit.diff)]
		case .multiEdit(let path, let edits):
			edits.map { FileDiff(path: path, diff: $0.diff) }
		case .write(let path, let content):
			[FileDiff(path: path, diff: TextDiff(old: result?.structured?["originalFile"]?.stringValue ?? "", new: content))]
		default:
			[]
		}
	}
}

/// A diff with the file it applies to.
struct FileDiff: Hashable {
	let path: String
	let diff: TextDiff
}
