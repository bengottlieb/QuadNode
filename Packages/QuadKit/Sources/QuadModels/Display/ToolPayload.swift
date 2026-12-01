import Foundation

/// Tool-specific interpretation of a tool_use `input`, for diff and command display.
public enum ToolPayload: Sendable, Hashable {
	case edit(FileEdit)
	case multiEdit(filePath: String, edits: [FileEdit])
	case write(filePath: String, content: String)
	case bash(BashCommand)
	case other

	public init(toolName: String, input: JSONValue) {
		let filePath = input["file_path"]?.stringValue ?? ""
		switch toolName {
		case "Edit":
			self = FileEdit(filePath: filePath, json: input).map(ToolPayload.edit) ?? .other
		case "MultiEdit":
			let edits = (input["edits"]?.arrayValue ?? []).compactMap { FileEdit(filePath: filePath, json: $0) }
			self = .multiEdit(filePath: filePath, edits: edits)
		case "Write":
			self = .write(filePath: filePath, content: input["content"]?.stringValue ?? "")
		case "Bash":
			guard let command = input["command"]?.stringValue else { self = .other; return }
			self = .bash(BashCommand(command: command, description: input["description"]?.stringValue, timeoutMs: input["timeout"]?.intValue))
		default:
			self = .other
		}
	}
}

/// One string replacement from Edit/MultiEdit.
public struct FileEdit: Sendable, Hashable {
	public let filePath: String
	public let oldString: String
	public let newString: String
	public let replaceAll: Bool

	public init(filePath: String, oldString: String, newString: String, replaceAll: Bool = false) {
		self.filePath = filePath
		self.oldString = oldString
		self.newString = newString
		self.replaceAll = replaceAll
	}

	init?(filePath: String, json: JSONValue) {
		guard let old = json["old_string"]?.stringValue, let new = json["new_string"]?.stringValue else { return nil }
		self.init(filePath: filePath, oldString: old, newString: new, replaceAll: json["replace_all"]?.boolValue ?? false)
	}

	public var diff: TextDiff { TextDiff(old: oldString, new: newString) }
}

public struct BashCommand: Sendable, Hashable {
	public let command: String
	public let description: String?
	public let timeoutMs: Int?

	public init(command: String, description: String? = nil, timeoutMs: Int? = nil) {
		self.command = command
		self.description = description
		self.timeoutMs = timeoutMs
	}
}
