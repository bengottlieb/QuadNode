import Foundation
import QuadModels
import QuadSessions

/// Desktop-app style one-line descriptions of tool calls: "Edited Foo.swift", "Ran swift test", "Read 3 files".
enum ToolPhrase {
	enum Category: Hashable {
		case read, edit, command, search, web, subagent, todo, other

		init(_ name: String) {
			switch name {
			case "Read", "NotebookRead": self = .read
			case "Edit", "MultiEdit", "Write", "NotebookEdit": self = .edit
			case "Bash", "BashOutput", "KillShell": self = .command
			case "Grep", "Glob", "LS": self = .search
			case "WebFetch", "WebSearch": self = .web
			case "Agent", "Task": self = .subagent
			case "TodoWrite": self = .todo
			default: self = .other
			}
		}

		/// Calls by category, in order of each category's first call.
		static func grouped(_ calls: [ToolCall]) -> [(category: Category, calls: [ToolCall])] {
			var order: [Category] = []
			var byCategory: [Category: [ToolCall]] = [:]
			for call in calls {
				let category = Category(call.name)
				if byCategory[category] == nil { order.append(category) }
				byCategory[category, default: []].append(call)
			}
			return order.map { ($0, byCategory[$0] ?? []) }
		}
	}

	/// Several calls of one kind; in the present tense while any of them hasn't finished ("Running 2 commands").
	static func phrase(_ category: Category, calls: [ToolCall]) -> String {
		guard calls.count > 1 else { return calls.first.map(phrase) ?? "" }
		let finished = calls.allSatisfy { $0.result != nil }
		func verb(_ past: String, _ present: String) -> String { finished ? past : present }
		switch category {
		case .read:
			let files = Set(calls.map(path))
			return verb("Read", "Reading") + (files.count == 1 ? " \(fileName(files.first ?? ""))" : " \(files.count) files")
		case .edit:
			let files = Set(calls.map(path))
			return verb("Edited", "Editing") + (files.count == 1 ? " \(fileName(files.first ?? ""))" : " \(files.count) files")
		case .command: return verb("Ran", "Running") + " \(calls.count) commands"
		case .search: return verb("Ran", "Running") + " \(calls.count) searches"
		case .web: return verb("Fetched", "Fetching") + " \(calls.count) pages"
		case .subagent: return verb("Ran", "Running") + " \(calls.count) subagents"
		case .todo: return verb("Updated", "Updating") + " the to-do list"
		case .other: return verb("Used", "Using") + " \(calls.count) tools"
		}
	}

	/// One call: what it did and to what, or what it's doing while it hasn't finished ("Running swift test").
	static func phrase(_ call: ToolCall) -> String {
		let input = call.input
		let finished = call.result != nil
		func verb(_ past: String, _ present: String) -> String { finished ? past : present }
		switch call.name {
		case "Read", "NotebookRead": return verb("Read", "Reading") + " " + fileName(path(call))
		case "Write":
			guard finished else { return "Writing " + fileName(path(call)) }
			return (call.result?.structured?["type"]?.stringValue == "create" ? "Created " : "Wrote ") + fileName(path(call))
		case "Edit", "MultiEdit", "NotebookEdit": return verb("Edited", "Editing") + " " + fileName(path(call))
		case "Bash": return verb("Ran", "Running") + " " + (input["command"]?.stringValue.flatMap(ToolSummary.oneLine) ?? "a command")
		case "Grep", "Glob": return verb("Searched", "Searching") + " for " + (input["pattern"]?.stringValue.flatMap(ToolSummary.oneLine) ?? "files")
		case "WebSearch": return verb("Searched", "Searching") + " the web for " + (input["query"]?.stringValue.flatMap(ToolSummary.oneLine) ?? "…")
		case "WebFetch": return verb("Fetched", "Fetching") + " " + (input["url"]?.stringValue.flatMap { URL(string: $0)?.host() } ?? "a page")
		case "Agent", "Task": return verb("Ran", "Running") + " subagent: " + (ToolSummary.summary(name: call.name, input: input) ?? "task")
		case "TodoWrite": return verb("Updated", "Updating") + " the to-do list"
		case "Tool result": return "Got a tool result"
		default: return ToolSummary.summary(name: call.name, input: input).map { "\(call.name): \($0)" } ?? verb("Used", "Using") + " " + call.name
		}
	}

	static func path(_ call: ToolCall) -> String {
		(call.input["file_path"] ?? call.input["notebook_path"] ?? call.input["path"])?.stringValue ?? ""
	}

	static func fileName(_ path: String) -> String {
		path.isEmpty ? "a file" : URL(filePath: path).lastPathComponent
	}
}
