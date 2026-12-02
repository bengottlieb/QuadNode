import Foundation
import QuadModels

/// Builds transcript JSONL lines in the CLI's on-disk format.
enum TranscriptBuilder {
	static let cwd = "/Users/me/my.project"

	static func line(_ object: [String: Any]) -> String {
		let data = try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
		return String(decoding: data, as: UTF8.self)
	}

	/// `type` first, as the CLI writes metadata lines.
	static func metadata(_ type: String, _ fields: [String: Any]) -> String {
		let rest = line(fields.merging(["sessionId": "s"]) { a, _ in a })
		return "{\"type\":\"\(type)\"," + rest.dropFirst()
	}

	static func chained(_ type: String, _ uuid: String, parent: String?, _ extra: [String: Any]) -> String {
		var object: [String: Any] = ["type": type, "uuid": uuid, "parentUuid": parent ?? NSNull(), "cwd": cwd, "sessionId": "s", "isSidechain": false, "timestamp": "2026-11-30T10:00:00.000Z"]
		object.merge(extra) { _, new in new }
		return line(object)
	}

	/// `line` (from `chained` and the helpers built on it) with another timestamp.
	static func at(_ timestamp: String, _ line: String) -> String {
		line.replacingOccurrences(of: "2026-11-30T10:00:00.000Z", with: timestamp)
	}

	static func user(_ uuid: String, parent: String?, _ text: String, meta: Bool = false) -> String {
		chained("user", uuid, parent: parent, ["message": ["role": "user", "content": text], "isMeta": meta])
	}

	static func assistant(_ uuid: String, parent: String?, id: String, _ text: String) -> String {
		chained("assistant", uuid, parent: parent, ["message": ["id": id, "role": "assistant", "content": [["type": "text", "text": text]]]])
	}

	static func toolUse(_ uuid: String, parent: String?, id: String, tool: String) -> String {
		let block: [String: Any] = ["type": "tool_use", "id": tool, "name": "Bash", "input": ["command": "ls"]]
		return chained("assistant", uuid, parent: parent, ["message": ["id": id, "role": "assistant", "content": [block]]])
	}

	static func toolResult(_ uuid: String, parent: String?, tool: String) -> String {
		let block: [String: Any] = ["type": "tool_result", "tool_use_id": tool, "content": "result \(tool)"]
		return chained("user", uuid, parent: parent, ["message": ["role": "user", "content": [block]]])
	}

	static func compactBoundary(_ uuid: String, logicalParent: String) -> String {
		chained("system", uuid, parent: nil, ["subtype": "compact_boundary", "logicalParentUuid": logicalParent, "content": "Conversation compacted"])
	}

	static func lastPrompt(_ prompt: String, leaf: String) -> String { metadata("last-prompt", ["lastPrompt": prompt, "leafUuid": leaf]) }
	static func customTitle(_ title: String) -> String { metadata("custom-title", ["customTitle": title]) }
	static func agentName(_ name: String) -> String { metadata("agent-name", ["agentName": name]) }

	static func entries(_ lines: [String]) throws -> [TranscriptEntry] {
		try lines.map { try JSONLines.decode(TranscriptEntry.self, from: $0) }
	}
}

extension Transcript {
	/// Texts of the visible user/assistant text items and tool ids, for compact assertions.
	var summaryTexts: [String] {
		items.compactMap { item in
			switch item.kind {
			case .userText(let text), .assistantText(let text), .systemNotice(let text), .compactSummary(let text): text
			case .queuedPrompt(let text): "queued \(text)"
			case .userImage(let image): "image \(image.count)"
			case .event(let event): "event \(event.title)"
			case .toolUse(let use): "use \(use.id)"
			case .toolResult(let result): "result \(result.toolUseId)"
			case .thinking: nil
			}
		}
	}
}
