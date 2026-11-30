import Foundation

/// A session's displayable history plus the metadata a list row needs.
public struct Conversation: Sendable, Hashable, Identifiable {
	public let id: String
	public var title: String?
	public var cwd: String?
	public var items: [ConversationItem]

	public init(id: String, title: String? = nil, cwd: String? = nil, items: [ConversationItem] = []) {
		self.id = id
		self.title = title
		self.cwd = cwd
		self.items = items
	}
}

public extension Conversation {
	/// Builds a conversation from a transcript's entries in file order. Only the visible branch is shown
	/// (see `mainThread(_:)`: dead branches left by rewinds/edits are pruned). Skips meta and sidechain
	/// entries; the latest custom-title wins, falling back to a legacy summary.
	init(sessionId: String, entries: [TranscriptEntry]) {
		self.init(id: sessionId)
		var summary: String?
		for entry in Conversation.mainThread(entries) + entries.filter({ $0.envelope == nil }) {
			switch entry {
			case .user(let message), .assistant(let message):
				guard message.envelope.isMeta != true, message.envelope.isSidechain != true else { continue }
				if cwd == nil { cwd = message.envelope.cwd }
				let prefix = message.envelope.uuid ?? "\(items.count)"
				if message.envelope.isCompactSummary == true {
					let text = message.message.content.compactMap { if case .text(let text) = $0 { text } else { nil } }.joined(separator: "\n")
					items.append(ConversationItem(id: "\(prefix)#0", date: message.envelope.date, kind: .compactSummary(text)))
					continue
				}
				items += ConversationItem.items(from: message.message, idPrefix: prefix, date: message.envelope.date, toolUseResult: message.toolUseResult)
			case .system(let system) where system.subtype == "compact_boundary":
				let id = system.envelope.uuid ?? "\(items.count)"
				items.append(ConversationItem(id: id, date: system.envelope.date, kind: .systemNotice(system.content ?? "Conversation compacted")))
			case .customTitle(_, let newTitle):
				title = newTitle
			case .summary(let text, _):
				summary = summary ?? text
			default:
				break
			}
		}
		if title == nil { title = summary }
	}
}
