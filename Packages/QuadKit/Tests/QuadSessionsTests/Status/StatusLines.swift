import Foundation
import QuadModels
@testable import QuadSessions

/// Synthesized transcript lines shaped like the CLI's (probed on 2.1.332, docs/protocol.md "Session status signals"),
/// each at `t` seconds after `StatusLines.start`.
enum StatusLines {
	typealias B = TranscriptBuilder
	static let start = Date(timeIntervalSince1970: 1_800_000_000)

	static func stamp(_ t: Double) -> String {
		Date.ISO8601FormatStyle(includingFractionalSeconds: true).format(start.addingTimeInterval(t))
	}

	static func entry(_ type: String, _ t: Double, _ extra: [String: Any]) -> String {
		B.chained(type, "\(type)-\(t)-\(UUID().uuidString.prefix(4))", parent: nil, extra.merging(["timestamp": stamp(t)]) { a, _ in a })
	}

	static func prompt(_ text: String, at t: Double) -> String {
		entry("user", t, ["message": ["role": "user", "content": text]])
	}

	static func toolUse(_ id: String, _ name: String, _ input: [String: Any], at t: Double, model: String = "claude-haiku-5-5") -> String {
		let block: [String: Any] = ["type": "tool_use", "id": id, "name": name, "input": input]
		let usage: [String: Any] = ["input_tokens": 10, "cache_read_input_tokens": 20_000, "cache_creation_input_tokens": 500, "output_tokens": 40]
		return entry("assistant", t, ["message": ["id": "msg_\(id)", "role": "assistant", "model": model, "content": [block], "usage": usage]])
	}

	static func toolResult(_ id: String, at t: Double, output: [String: Any]? = nil) -> String {
		let block: [String: Any] = ["type": "tool_result", "tool_use_id": id, "content": "done"]
		var extra: [String: Any] = ["message": ["role": "user", "content": [block]]]
		if let output { extra["toolUseResult"] = output }
		return entry("user", t, extra)
	}

	static func text(_ text: String, at t: Double) -> String {
		entry("assistant", t, ["message": ["id": "msg_t\(t)", "role": "assistant", "model": "claude-haiku-5-5", "content": [["type": "text", "text": text]]]])
	}

	static func system(_ subtype: String, at t: Double, _ extra: [String: Any] = [:]) -> String {
		entry("system", t, extra.merging(["subtype": subtype]) { a, _ in a })
	}

	static func notification(_ taskId: String, status: String = "completed") -> String {
		"<task-notification>\n<task-id>\(taskId)</task-id>\n<tool-use-id>toolu_x</tool-use-id>\n<status>\(status)</status>\n<summary>Done</summary>\n</task-notification>"
	}

	static func queuedNotification(_ taskId: String) -> String {
		B.metadata("queue-operation", ["operation": "enqueue", "content": notification(taskId), "timestamp": stamp(0)])
	}

	static func fold(_ lines: [String], subagent: Bool = false) throws -> TranscriptActivity {
		var activity = TranscriptActivity(isSubagent: subagent)
		activity.absorb(try B.entries(lines))
		return activity
	}
}
