import Foundation
import QuadModels

/// Transcript history (from disk or a live tail), already converted to `ConversationItem`s.
extension ChatFold {
	public init(history: [ConversationItem]) {
		self.init()
		append(history: history)
	}

	/// Builds the fold for a whole transcript off the main actor (transcripts can be hundreds of MB).
	/// `Conversation` prunes dead branches, so live views rebuild from all entries rather than appending.
	/// Each turn ends with a token footnote from its responses' `message.usage` (disk has no cost or duration).
	@concurrent public static func build(sessionId: String, entries: [TranscriptEntry]) async -> ChatFold {
		var fold = ChatFold()
		fold.append(history: Conversation(sessionId: sessionId, entries: entries).items, turnUsages: Conversation.turnUsages(entries))
		return fold
	}

	/// Appends history, closing each turn (before the next typed prompt, and at the end) with its usage footnote.
	mutating func append(history: [ConversationItem], turnUsages: [TurnUsage]) {
		let byPrompt = Dictionary(turnUsages.map { ($0.promptUUID ?? "", $0) }) { first, _ in first }
		var current = byPrompt[""]
		var currentPrompt = ""
		for item in history {
			let prompt = String(item.id.prefix { $0 != "#" })
			if case .userText = item.kind, prompt != currentPrompt, let next = byPrompt[prompt] {
				appendFooter(current)
				current = next
				currentPrompt = prompt
			}
			append(history: [item])
		}
		appendFooter(current)
	}

	private mutating func appendFooter(_ usage: TurnUsage?) {
		guard let usage else { return }
		let summary = TurnSummary(isError: false, inputTokens: usage.inputTokens, outputTokens: usage.outputTokens, cacheReadTokens: usage.cacheReadTokens, cacheWriteTokens: usage.cacheWriteTokens)
		guard !summary.footnote.isEmpty else { return }
		append(.turnEnd(summary), id: "usage-\(usage.promptUUID ?? "start")")
	}

	public mutating func append(history: [ConversationItem]) {
		for item in history {
			switch item.kind {
			case .userText(let text):
				append(.user(text), id: item.id, isSidechain: item.isSidechain)
			case .assistantText(let text):
				append(.assistant(text, isStreaming: false), id: item.id, isSidechain: item.isSidechain)
			case .thinking(let text):
				append(.thinking(text, isStreaming: false), id: item.id, isSidechain: item.isSidechain)
			case .toolUse(let use):
				upsertTool(ToolCall(id: use.id, name: use.name, input: use.input), isSidechain: item.isSidechain)
			case .toolResult(let result):
				attach(result, isSidechain: item.isSidechain)
			case .compactSummary(let text):
				append(.compactSummary(text), id: item.id, isSidechain: item.isSidechain)
			case .systemNotice(let text):
				append(.notice(text), id: item.id, isSidechain: item.isSidechain)
			}
		}
	}
}
