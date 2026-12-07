import Foundation

/// A `queued_command` attachment: input that arrived while a turn was running and was absorbed into it
/// (also logged as `queue-operation` enqueue/remove `absorbed_mid_turn` lines, which aren't chained).
/// Prompts the user sent have `commandMode: "prompt"` and `origin.kind: "human"` (no `origin` in `-p` stream-json
/// sessions); task notifications, subagent hand-backs (`peer`) and coordinator messages use the same attachment.
public struct QueuedCommand: Sendable, Hashable {
	/// The text: `prompt` is a string, or content blocks (text blocks joined; images left out).
	public let prompt: String
	/// `prompt`, `task-notification`, or missing.
	public let commandMode: String?
	/// `origin.kind`: `human`, `task-notification`, `peer`, `coordinator`, or nil when absent.
	public let originKind: String?

	public init?(_ attachment: JSONValue) {
		guard attachment["type"]?.stringValue == "queued_command" else { return nil }
		prompt = attachment["prompt"].flatMap(Self.text) ?? ""
		commandMode = attachment["commandMode"]?.stringValue
		originKind = attachment["origin"]?["kind"]?.stringValue
	}

	/// A string, or content blocks' text joined (images left out); nil for anything else.
	static func text(_ value: JSONValue) -> String? {
		if let string = value.stringValue { return string }
		guard let blocks = value.arrayValue else { return nil }
		return blocks.compactMap { $0["type"]?.stringValue == "text" ? $0["text"]?.stringValue : nil }.joined(separator: "\n")
	}

	/// A prompt the user typed (not a notification or another agent's message).
	public var isHumanPrompt: Bool {
		commandMode == "prompt" && (originKind == nil || originKind == "human")
	}
}

public extension TranscriptAttachment {
	var queuedCommand: QueuedCommand? { QueuedCommand(attachment) }
}
