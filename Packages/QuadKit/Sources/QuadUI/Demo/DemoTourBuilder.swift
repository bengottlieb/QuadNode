import Foundation

#if DEBUG
	/// Writes chained transcript lines in the CLI's on-disk format, one entry per call, `seconds` after `start`.
	struct DemoTourBuilder {
		let sessionId: String
		let cwd: String
		let start: Date
		private(set) var lines: [String] = []
		private var parent: String?

		init(sessionId: String, cwd: String, start: Date) {
			self.sessionId = sessionId
			self.cwd = cwd
			self.start = start
		}

		mutating func prompt(_ seconds: Double, _ text: String) {
			add(seconds, ["type": "user", "message": ["role": "user", "content": text]])
		}

		/// An assistant entry: `text` and/or tool calls `(id, name, input)`.
		mutating func reply(_ seconds: Double, text: String? = nil, tools: [(String, String, [String: Any])] = [], output: Int = 120) {
			var blocks: [[String: Any]] = text.map { [["type": "text", "text": $0]] } ?? []
			blocks += tools.map { ["type": "tool_use", "id": $0.0, "name": $0.1, "input": $0.2] }
			let usage = ["input_tokens": 6, "cache_read_input_tokens": 18_000, "cache_creation_input_tokens": 900, "output_tokens": output]
			add(seconds, ["type": "assistant", "message": ["id": "msg_\(lines.count)", "role": "assistant", "model": "claude-opus-5-5", "content": blocks, "usage": usage]])
		}

		mutating func result(_ seconds: Double, _ toolId: String, _ text: String, isError: Bool = false, structured: [String: Any]? = nil) {
			var entry: [String: Any] = ["type": "user", "message": ["role": "user", "content": [["type": "tool_result", "tool_use_id": toolId, "content": text, "is_error": isError]]]]
			entry["toolUseResult"] = structured
			add(seconds, entry)
		}

		private mutating func add(_ seconds: Double, _ fields: [String: Any]) {
			let uuid = String(format: "d0000000-0000-4000-8000-%012d", lines.count + 1)
			var entry: [String: Any] = ["uuid": uuid, "parentUuid": parent ?? NSNull(), "sessionId": sessionId, "cwd": cwd, "isSidechain": false, "gitBranch": "main", "timestamp": Date.ISO8601FormatStyle(includingFractionalSeconds: true).format(start.addingTimeInterval(seconds))]
			entry.merge(fields) { _, new in new }
			guard let data = try? JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys, .withoutEscapingSlashes]) else { return }
			lines.append(String(decoding: data, as: UTF8.self))
			parent = uuid
		}
	}
#endif
