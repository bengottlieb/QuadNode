import Foundation

/// The parts of a chained `user` / `assistant` transcript entry the guard looks at.
struct TurnEntry: Sendable, Hashable {
	enum Kind: Sendable, Hashable {
		/// A prompt someone submitted (typed, or sent by an SDK host such as an app).
		case prompt
		/// Model output (not a `<synthetic>` placeholder).
		case modelReply
		/// Anything else: tool results, meta/injected text, local commands, notifications, summaries.
		case other
	}

	var kind: Kind
	var sessionId: String?
	/// `promptId` (user entries only; matches the UserPromptSubmit hook's `prompt_id`).
	var promptId: String?
	/// `cli`, `claude-desktop`, `sdk-cli`, ...: which kind of client's process wrote it.
	var entrypoint: String?

	/// Parses one transcript line; nil for anything that isn't a main-chain user/assistant entry.
	/// Lines starting with another `"type"` (bookkeeping such as `api-request-blob`, often large) are skipped unparsed.
	static func parse(_ line: Data) -> TurnEntry? {
		if let type = leadingType(line), type != "user", type != "assistant" { return nil }
		guard let object = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { return nil }
		return TurnEntry(object: object)
	}

	/// Nil unless `object` is a main-chain user/assistant entry.
	init?(object: [String: Any]) {
		guard object["isSidechain"] as? Bool != true, object["uuid"] is String else { return nil }
		let kind: Kind
		switch object["type"] as? String {
		case "user": kind = Self.isPrompt(object) ? .prompt : .other
		case "assistant": kind = ((object["message"] as? [String: Any])?["model"] as? String) == "<synthetic>" ? .other : .modelReply
		default: return nil
		}
		self.init(kind: kind, sessionId: object["sessionId"] as? String, promptId: object["promptId"] as? String, entrypoint: object["entrypoint"] as? String)
	}

	init(kind: Kind, sessionId: String?, promptId: String?, entrypoint: String?) {
		self.kind = kind
		self.sessionId = sessionId
		self.promptId = promptId
		self.entrypoint = entrypoint
	}

	/// A user entry that starts a turn from outside the process: not meta, not a compaction summary,
	/// not tool results, not a notification/peer message, not a `<local-command>`-style tag.
	private static func isPrompt(_ object: [String: Any]) -> Bool {
		guard object["isMeta"] as? Bool != true, object["isCompactSummary"] as? Bool != true else { return false }
		if let origin = object["turnOrigin"] as? String, origin != "human", origin != "sdk" { return false }
		if object["promptSource"] as? String == "system" { return false }
		let content = (object["message"] as? [String: Any])?["content"]
		let text: String
		if let string = content as? String {
			text = string
		} else if let blocks = content as? [[String: Any]], let first = blocks.first(where: { $0["type"] as? String != "tool_result" }) {
			text = first["text"] as? String ?? ""
		} else {
			return false
		}
		return !startsWithTag(text)
	}

	/// `<command-name>`, `<local-command-stdout>`, `<task-notification>`, `<bash-input>`, ...
	private static func startsWithTag(_ text: String) -> Bool {
		let trimmed = text.drop { $0.isWhitespace }
		guard trimmed.first == "<", let close = trimmed.firstIndex(of: ">") else { return false }
		let name = trimmed[trimmed.index(after: trimmed.startIndex)..<close]
		return !name.isEmpty && name.allSatisfy { ($0.isASCII && $0.isLowercase) || $0 == "-" || $0 == "_" }
	}

	/// The value of a leading `{"type":"…"` (how the CLI serializes bookkeeping entries), else nil.
	static func leadingType(_ line: Data) -> String? {
		let prefix = Array("{\"type\":\"".utf8)
		guard line.count > prefix.count, line.prefix(prefix.count).elementsEqual(prefix) else { return nil }
		let rest = line.dropFirst(prefix.count).prefix(48)
		guard let end = rest.firstIndex(of: UInt8(ascii: "\"")) else { return nil }
		return String(decoding: rest[rest.startIndex..<end], as: UTF8.self)
	}
}
