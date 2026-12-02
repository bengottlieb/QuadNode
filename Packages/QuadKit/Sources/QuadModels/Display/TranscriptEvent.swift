import Foundation

/// User content that isn't a typed prompt: a slash command, a `!` shell command, their output, a background
/// task's notification, a note from the host app, a message from another session. Shown as a one-line row,
/// expandable to `detail`; never starts a turn.
public struct TranscriptEvent: Sendable, Hashable {
	public enum Kind: Sendable, Hashable {
		/// `<command-name>/x</command-name><command-args>…`
		case command
		/// `<bash-input>…</bash-input><bash-stdout>…`
		case shell
		/// `<local-command-stdout>` / `<bash-stdout>` in an entry of its own.
		case output
		/// `<task-notification>`
		case taskNotification
		/// A host-synthetic `<system-reminder>` (with `<side-sessions-event>`): news about linked sessions.
		case hostNote
		/// `<cross-session-message>`
		case sessionMessage
		/// Any other content wholly wrapped in one tag.
		case other
	}

	public let kind: Kind
	public var title: String
	/// Shown when expanded; empty when there's nothing more.
	public var detail: String

	public init(kind: Kind, title: String, detail: String = "") {
		self.kind = kind
		self.title = title
		self.detail = detail
	}

	/// Something the user did themselves (a slash command, a `!` command, or their output).
	public var isUserAction: Bool {
		switch kind {
		case .command, .shell, .output: true
		default: false
		}
	}
}

/// What one text block of a user entry shows as.
public enum UserText: Sendable, Hashable {
	case prompt(String)
	case event(TranscriptEvent)
	/// Injected context (`<system-reminder>`), not shown.
	case hidden

	/// Classifies a user text block. `isHostSynthetic`: the entry's `turnOrigin` is `host_synthetic` (the desktop
	/// app wrote it), so a lone reminder is a note to show rather than hidden context.
	public static func parse(_ text: String, isHostSynthetic: Bool = false) -> UserText {
		let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
		let (reminders, rest) = TaggedText.strippingLeading("system-reminder", from: trimmed)
		if !reminders.isEmpty, rest.isEmpty || TaggedText.leadingTag(rest) == "side-sessions-event" {
			guard isHostSynthetic || !rest.isEmpty else { return .hidden }
			let detail = (reminders + [TaggedText.inner("side-sessions-event", in: rest) ?? ""]).filter { !$0.isEmpty }
			return .event(TranscriptEvent(kind: .hostNote, title: "Note from linked sessions", detail: detail.joined(separator: "\n\n")))
		}
		guard let tag = TaggedText.leadingTag(rest) else { return rest.isEmpty ? .hidden : .prompt(rest) }
		return tagged(tag, rest)
	}

	private static func tagged(_ tag: String, _ text: String) -> UserText {
		func inner(_ name: String) -> String { TaggedText.inner(name, in: text) ?? "" }
		switch tag {
		case "pasted_content":
			return .prompt(TaggedText.unwrapping("pasted_content", in: text))
		case "command-name", "command-message":
			let name = inner("command-name").isEmpty ? "/" + inner("command-message") : inner("command-name")
			let title = [name, inner("command-args")].filter { !$0.isEmpty }.joined(separator: " ")
			return .event(TranscriptEvent(kind: .command, title: title, detail: inner("local-command-stdout")))
		case "side-sessions-event":
			return .event(TranscriptEvent(kind: .hostNote, title: "Note from linked sessions", detail: inner(tag)))
		case "local-command-stdout", "local-command-stderr":
			return .event(TranscriptEvent(kind: .output, title: "Command output", detail: inner(tag)))
		case "bash-input":
			let output = [inner("bash-stdout"), inner("bash-stderr")].filter { !$0.isEmpty }.joined(separator: "\n")
			return .event(TranscriptEvent(kind: .shell, title: "! " + inner("bash-input"), detail: output))
		case "bash-stdout", "bash-stderr":
			let output = [inner("bash-stdout"), inner("bash-stderr")].filter { !$0.isEmpty }.joined(separator: "\n")
			return .event(TranscriptEvent(kind: .output, title: "Shell output", detail: output))
		case "task-notification":
			let status = inner("status")
			let state = status.isEmpty || status == "completed" ? "finished" : status
			let summary = inner("summary")
			let title = "Background task \(state)" + (summary.isEmpty ? "" : ": \(summary)")
			return .event(TranscriptEvent(kind: .taskNotification, title: title, detail: inner("result")))
		case "cross-session-message":
			let name = TaggedText.attribute("from-name", in: text) ?? TaggedText.attribute("name", in: text)
			let title = name.map { "Message from “\($0)”" } ?? "Message from another session"
			return .event(TranscriptEvent(kind: .sessionMessage, title: title, detail: inner(tag)))
		default:
			// Only content wholly wrapped in an unknown tag; a typed prompt may start with HTML (`<div> …`).
			guard TaggedText.isWhollyWrapped(text, in: tag) else { return .prompt(text) }
			return .event(TranscriptEvent(kind: .other, title: tag.replacing("-", with: " ").replacing("_", with: " ").capitalized, detail: text))
		}
	}
}
