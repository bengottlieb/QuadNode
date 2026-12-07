import Foundation
import QuadModels

/// Transcript history (from disk or a live tail), already converted to `TranscriptItem`s.
extension TranscriptFold {
	public init(history: [TranscriptItem]) {
		self.init()
		append(history: history)
	}

	@concurrent static func build(history: [TranscriptItem]) async -> TranscriptFold {
		TranscriptFold(history: history)
	}

	/// Builds the fold for a whole transcript off the main actor (transcripts can be hundreds of MB).
	/// `Transcript` prunes dead branches, so live views rebuild from all entries rather than appending.
	/// Each turn ends with a token footnote from its responses' `message.usage` (disk has no cost or duration).
	/// `omitsEarlierHistory` (a followed transcript that starts mid-way) puts a notice saying so first.
	/// `includesQueuedPrompts`: see `Transcript.init`; off for a hosted session's history (its old process is gone).
	@concurrent public static func build(sessionId: String, entries: [TranscriptEntry], omitsEarlierHistory: Bool = false, includesQueuedPrompts: Bool = true) async -> TranscriptFold {
		var fold = TranscriptFold()
		if omitsEarlierHistory { fold.append(.notice("Earlier history isn't loaded"), id: "earlier-history", date: nil) }
		fold.append(history: Transcript(sessionId: sessionId, entries: entries, includesQueuedPrompts: includesQueuedPrompts).items, turnUsages: Transcript.turnUsages(entries))
		return fold
	}

	/// Appends history, closing each turn (before the next typed prompt, and at the end) with its usage footnote.
	mutating func append(history: [TranscriptItem], turnUsages: [TurnUsage]) {
		let byPrompt = Dictionary(turnUsages.map { ($0.promptUUID ?? "", $0) }) { first, _ in first }
		var current = byPrompt[""]
		var currentPrompt = ""
		for item in history {
			let prompt = String(item.id.prefix { $0 != "#" })
			if item.isPrompt, prompt != currentPrompt, let next = byPrompt[prompt] {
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
		append(.turnEnd(summary), id: "usage-\(usage.promptUUID ?? "start")", date: nil)
	}

	public mutating func append(history: [TranscriptItem]) {
		for item in history {
			switch item.kind {
			case .userText(let text):
				append(.user(text), id: item.id, isSidechain: item.isSidechain, date: item.date)
			case .queuedPrompt(let text):
				append(.queuedPrompt(text), id: item.id, isSidechain: item.isSidechain, date: item.date)
			case .userImage(let image):
				append(.userImage(image), id: item.id, isSidechain: item.isSidechain, date: item.date)
			case .event(let event):
				append(event: event, id: item.id, isSidechain: item.isSidechain, date: item.date)
			case .assistantText(let text):
				append(.assistant(text, isStreaming: false), id: item.id, isSidechain: item.isSidechain, date: item.date)
			case .thinking(let text):
				append(.thinking(text, isStreaming: false), id: item.id, isSidechain: item.isSidechain, date: item.date)
			case .toolUse(let use):
				upsertTool(ToolCall(id: use.id, name: use.name, input: use.input), isSidechain: item.isSidechain, date: item.date)
			case .toolResult(let result):
				attach(result, isSidechain: item.isSidechain, date: item.date)
			case .compactSummary(let text):
				append(.compactSummary(text), id: item.id, isSidechain: item.isSidechain, date: item.date)
			case .systemNotice(let text):
				append(.notice(text), id: item.id, isSidechain: item.isSidechain, date: item.date)
			}
		}
	}
}

private extension TranscriptItem {
	var isPrompt: Bool {
		switch kind {
		case .userText, .userImage: true
		default: false
		}
	}
}
