import Foundation
import QuadModels

/// A Codex session's history as transcript lines, so other nodes can follow it like a `claude` transcript (docs/protocol.md
/// §6): one JSON line (sorted keys) per app-server history entry,
/// `{"type":"codex-item","turnId":…,"item":{…},"startedAtMs":…,"completedAtMs":…}`. The log is append-only: an entry that
/// changed is appended again, and reading keeps the last line for each `turnId/item.id` at its first line's position.
public enum CodexTranscriptLine {
	public static let type = "codex-item"

	/// An app-server history entry in the line's shape; missing times are left out.
	public static func entry(item: JSONValue, turnID: String, startedAtMs: Double?, completedAtMs: Double?) -> JSONValue {
		var fields: [String: JSONValue] = ["type": .string(type), "turnId": .string(turnID), "item": item]
		if let startedAtMs { fields["startedAtMs"] = .number(startedAtMs) }
		if let completedAtMs { fields["completedAtMs"] = .number(completedAtMs) }
		return .object(fields)
	}

	/// `<turnId>/<item id>`; nil for anything that isn't an entry.
	public static func key(of entry: JSONValue) -> String? {
		guard entry["type"]?.stringValue == type, let turn = entry["turnId"]?.stringValue, let id = entry["item"]?["id"]?.stringValue else { return nil }
		return "\(turn)/\(id)"
	}

	/// The entry as one line, without its newline.
	public static func encoded(_ entry: JSONValue) -> Data? {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
		return try? encoder.encode(entry)
	}

	/// The entries the lines hold: the last line for each key, at the position of its first; anything unreadable skipped.
	public static func entries(fromLines lines: some Sequence<Data>) -> [JSONValue] {
		var order = [String](), latest = [String: JSONValue]()
		for line in lines {
			guard let entry = try? JSONDecoder().decode(JSONValue.self, from: line), let key = key(of: entry) else { continue }
			if latest.updateValue(entry, forKey: key) == nil { order.append(key) }
		}
		return order.compactMap { latest[$0] }
	}

	public static func items(fromLines lines: some Sequence<Data>) -> [TranscriptItem] {
		items(fromEntries: entries(fromLines: lines))
	}

	/// The transcript items for entries, in order.
	public static func items(fromEntries entries: [JSONValue]) -> [TranscriptItem] {
		entries.flatMap { entry -> [TranscriptItem] in
			guard let item = entry["item"], let turn = entry["turnId"]?.stringValue else { return [] }
			let start = entry["startedAtMs"]?.doubleValue.map { Date(timeIntervalSince1970: $0 / 1000) }
			let end = entry["completedAtMs"]?.doubleValue.map { Date(timeIntervalSince1970: $0 / 1000) }
			return CodexHistoryItem.decode(item, turnID: turn, date: start ?? end, completedAt: end)
		}
	}
}
