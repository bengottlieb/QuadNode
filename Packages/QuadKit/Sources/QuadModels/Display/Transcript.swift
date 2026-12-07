import Foundation

/// A session's displayable history plus the metadata a list row needs.
public struct Transcript: Sendable, Hashable, Identifiable {
	public let id: String
	public var title: String?
	public var cwd: String?
	public var items: [TranscriptItem]

	public init(id: String, title: String? = nil, cwd: String? = nil, items: [TranscriptItem] = []) {
		self.id = id
		self.title = title
		self.cwd = cwd
		self.items = items
	}
}

public extension Transcript {
	/// Builds the transcript from a transcript's entries in file order. Only the visible branch is shown
	/// (see `activePath(_:)`: dead branches left by rewinds/edits are pruned). Skips meta and sidechain
	/// entries and `<system-reminder>` blocks; user text is classified by `UserText.parse`; shows prompts absorbed
	/// mid-turn (`queued_command`). `includesQueuedPrompts`: typed prompts still waiting in the CLI's input queue
	/// (`InputQueue`) follow at the end as queued prompts. The latest custom-title wins, falling back to a legacy summary.
	init(sessionId: String, entries: [TranscriptEntry], includesQueuedPrompts: Bool = true) {
		self.init(id: sessionId)
		var summary: String?
		for entry in Transcript.activePath(entries) + entries.filter({ $0.envelope == nil }) {
			switch entry {
			case .user(let message), .assistant(let message):
				guard message.envelope.isMeta != true, message.envelope.isSidechain != true else { continue }
				if cwd == nil { cwd = message.envelope.cwd }
				let prefix = message.envelope.uuid ?? "\(items.count)"
				if message.envelope.isCompactSummary == true {
					let text = message.message.content.compactMap { if case .text(let text) = $0 { text } else { nil } }.joined(separator: "\n")
					items.append(TranscriptItem(id: "\(prefix)#0", date: message.envelope.date, kind: .compactSummary(text)))
					continue
				}
				items += TranscriptItem.items(from: message.message, idPrefix: prefix, date: message.envelope.date, toolUseResult: message.toolUseResult, isHostSynthetic: message.isHostSynthetic)
			case .attachment(let attachment):
				guard let queued = attachment.queuedCommand, queued.isHumanPrompt, case .prompt(let text) = UserText.parse(queued.prompt) else { continue }
				let id = "\(attachment.envelope.uuid ?? "\(items.count)")#0"
				items.append(TranscriptItem(id: id, date: attachment.envelope.date, kind: .queuedPrompt(text)))
			case .system(let system) where system.subtype == "compact_boundary":
				let id = system.envelope.uuid ?? "\(items.count)"
				items.append(TranscriptItem(id: id, date: system.envelope.date, kind: .systemNotice(system.content ?? "Conversation compacted")))
			case .customTitle(_, let newTitle):
				title = newTitle
			case .summary(let text, _):
				summary = summary ?? text
			default:
				break
			}
		}
		if title == nil { title = summary }
		if includesQueuedPrompts { items += Self.queuedPromptItems(entries) }
	}

	/// Ids are `queue-<enqueue timestamp>#<n>`: stable while earlier entries don't change.
	private static func queuedPromptItems(_ entries: [TranscriptEntry]) -> [TranscriptItem] {
		var counts: [String: Int] = [:]
		return InputQueue(entries).items.compactMap { operation in
			guard let text = operation.humanPrompt else { return nil }
			let stamp = operation.timestamp ?? ""
			counts[stamp, default: -1] += 1
			return TranscriptItem(id: "queue-\(stamp)#\(counts[stamp] ?? 0)", date: operation.date, kind: .queuedPrompt(text))
		}
	}
}
