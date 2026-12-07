import Foundation
@testable import QuadModels

/// Builds transcript lines for queue tests: chained user/assistant/attachment rows and unchained `queue-operation`s.
struct QueueLines {
	private(set) var lines: [String] = []
	private var last: String?
	private var second = 0

	private mutating func stamp() -> String {
		second += 1
		return String(format: "2026-11-30T11:00:%02d.000Z", second % 60)
	}

	private mutating func chained(_ body: String) {
		let uuid = "u\(lines.count)"
		let parent = last.map { #""\#($0)""# } ?? "null"
		lines.append(#"{"type":\#(body),"parentUuid":\#(parent),"uuid":"\#(uuid)","isSidechain":false,"timestamp":"\#(stamp())","sessionId":"s"}"#)
		last = uuid
	}

	private static func json(_ text: String?) -> String {
		guard let text else { return "null" }
		return String(decoding: try! JSONEncoder().encode(text), as: UTF8.self)
	}

	mutating func user(_ text: String) {
		chained(#""user","message":{"role":"user","content":\#(Self.json(text))}"#)
	}

	mutating func assistant(_ text: String) {
		chained(#""assistant","message":{"role":"assistant","content":[{"type":"text","text":\#(Self.json(text))}]}"#)
	}

	/// A `queued_command` attachment: the agent absorbed the prompt mid-turn.
	mutating func absorbed(_ text: String, source: String? = nil, kind: String = "human") {
		let source = source.map { #","source_uuid":"\#($0)""# } ?? ""
		chained(#""attachment","attachment":{"type":"queued_command","prompt":\#(Self.json(text)),"commandMode":"prompt","origin":{"kind":"\#(kind)"}\#(source)}"#)
	}

	mutating func queue(_ operation: String, _ content: String? = nil, extra: String = "") {
		let content = content.map { #","content":\#(Self.json($0))"# } ?? ""
		lines.append(#"{"type":"queue-operation","operation":"\#(operation)","timestamp":"\#(stamp())","sessionId":"s"\#(content)\#(extra)}"#)
	}

	mutating func enqueue(_ content: String?) { queue("enqueue", content) }
	mutating func dequeue() { queue("dequeue") }

	mutating func remove(_ content: String?, id: String? = nil, reason: String = "absorbed_mid_turn") {
		let id = id.map { #","commandUuid":"\#($0)","deliveryId":"d-\#($0)""# } ?? ""
		queue("remove", content, extra: #","reason":"\#(reason)""# + id)
	}

	/// Repeats the last line (a tail that overlapped the initial read).
	mutating func replayLast() { lines.append(lines[lines.count - 1]) }

	func entries() throws -> [TranscriptEntry] {
		try lines.map { try JSONLines.decode(TranscriptEntry.self, from: $0) }
	}

	/// The built transcript's items, described: `user X`, `queued X`, `assistant X`, `event`.
	func shown(includesQueuedPrompts: Bool = true) throws -> [String] {
		Transcript(sessionId: "s", entries: try entries(), includesQueuedPrompts: includesQueuedPrompts).items.map { item in
			switch item.kind {
			case .userText(let text): "user \(text)"
			case .queuedPrompt(let text): "queued \(text)"
			case .assistantText(let text): "assistant \(text)"
			default: "event"
			}
		}
	}
}
