import Foundation
import QuadModels

extension CodexHistoryItem {
	func fileChanges() -> [TranscriptItem] {
		(raw["changes"]?.arrayValue ?? []).enumerated().flatMap { index, change -> [TranscriptItem] in
			guard let path = change["path"]?.stringValue, let diff = change["diff"]?.stringValue else { return [] }
			let fileID = "\(id)#file\(index)"
			var input: [String: JSONValue] = ["file_path": .string(path)]
			let name: String
			switch change["kind"]?["type"]?.stringValue {
			case "add":
				name = "Write"
				input["content"] = .string(diff)
			case "delete":
				name = "Edit"
				input["old_string"] = .string(diff)
				input["new_string"] = .string("")
			case "update":
				let edits = Self.hunks(of: diff)
				if edits.isEmpty {
					return tool("File change", input: change, output: diff, fileID: fileID)
				}
				name = "MultiEdit"
				input["file_path"] = change["kind"]?["move_path"]?.stringValue.map(JSONValue.string) ?? .string(path)
				input["edits"] = .array(edits)
			default:
				return tool("File change", input: change, output: diff, fileID: fileID)
			}
			return tool(name, input: .object(input), output: diff, fileID: fileID)
		}
	}

	/// Each unified diff hunk describes an independent old/new region; line numbers can jump between hunks.
	private static func hunks(of diff: String) -> [JSONValue] {
		var edits: [JSONValue] = []
		var old = ""
		var new = ""
		var inHunk = false
		func flush() {
			if !old.isEmpty || !new.isEmpty {
				edits.append(.object(["old_string": .string(old), "new_string": .string(new)]))
			}
			old = ""
			new = ""
		}
		for line in diff.split(separator: "\n", omittingEmptySubsequences: false) {
			if line.hasPrefix("@@") {
				flush()
				inHunk = true
			} else if inHunk {
				switch line.first {
				case "-": old += line.dropFirst() + "\n"
				case "+": new += line.dropFirst() + "\n"
				case " ":
					old += line.dropFirst() + "\n"
					new += line.dropFirst() + "\n"
				default: break
				}
			}
		}
		flush()
		return edits
	}
}
