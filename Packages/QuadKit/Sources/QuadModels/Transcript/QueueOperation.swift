import Foundation

/// A `queue-operation` line: the CLI's input queue. Not chained (no `uuid`/`parentUuid`), and `enqueue`/`dequeue`
/// carry no id: `enqueue` has `content` (missing for some SDK prompts), `dequeue` has neither, `remove` has `content`,
/// `reason` (`absorbed_mid_turn`, `delivered_to_agent`) and, on newer CLIs, `commandUuid` (= the `queued_command`
/// attachment's `source_uuid`) and `deliveryId`. See docs/protocol.md §1.
public struct QueueOperation: Sendable, Hashable {
	/// `enqueue`, `dequeue`, `remove`, or anything newer.
	public let operation: String
	/// The queued text: a string, or content blocks (text blocks joined).
	public let content: String?
	public let commandUUID: String?
	public let date: Date?
	public let timestamp: String?

	public init?(_ entry: TranscriptUnknownEntry) {
		guard entry.type == "queue-operation", let operation = entry.raw["operation"]?.stringValue else { return nil }
		self.operation = operation
		content = entry.raw["content"].flatMap(QueuedCommand.text)
		commandUUID = entry.raw["commandUuid"]?.stringValue
		timestamp = entry.raw["timestamp"]?.stringValue
		date = timestamp.flatMap(TranscriptEnvelope.parseDate)
	}

	/// A prompt the user typed, as shown (`UserText.parse` → prompt): not a notification, another agent's message,
	/// injected context, or a slash command (queued as its raw `/name args` text).
	public var humanPrompt: String? {
		guard let content, content.firstMatch(of: /^\s*\/[\w:-]+(\s|$)/) == nil, case .prompt(let text) = UserText.parse(content) else { return nil }
		return text
	}

	var isTaskNotification: Bool {
		content?.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("<task-notification>") == true
	}
}
