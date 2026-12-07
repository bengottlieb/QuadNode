import Foundation

/// A prompt the user typed plus everything up to the next one. Rows before the first prompt
/// (e.g. a compacted-history summary) form turn 0, which has no prompt.
struct TranscriptTurn: Sendable, Hashable, Identifiable {
	/// 1-based; 0 for rows before the first prompt.
	let number: Int
	let rows: [TranscriptRow]

	/// The first row's id: the prompt's, which is what scrolling to the turn targets.
	var id: String { rows.first?.id ?? "turn-\(number)" }

	var prompt: String? {
		guard number > 0 else { return nil }
		switch rows.first?.kind {
		case .user(let text): return text
		case .userImage(let image): return image.text ?? (image.count == 1 ? "Image" : "\(image.count) images")
		default: return nil
		}
	}

	/// The turn's footnote row (cost, tokens, duration), when the turn has finished.
	var summary: TurnSummary? {
		rows.lazy.compactMap { if case .turnEnd(let summary) = $0.kind { summary } else { nil } }.last
	}

	/// The agent's last main-agent text.
	var finalReply: String? {
		rows.last { !$0.isSidechain && $0.isAssistantText }.flatMap { if case .assistant(let text, _) = $0.kind { text } else { nil } }
	}

	/// Every tool call, the main agent's and its subagents'.
	var toolCalls: [ToolCall] {
		rows.compactMap { if case .tool(let call) = $0.kind { call } else { nil } }
	}

	/// From the first row to the last thing that happened (a row or a tool result). Notices and compacted-history
	/// summaries are left out: compaction happens between turns.
	var interval: DateInterval? {
		let dates = rows.filter(\.isActivity).compactMap(\.date) + toolCalls.compactMap(\.finishedAt)
		guard let start = dates.min(), let end = dates.max() else { return nil }
		return DateInterval(start: start, end: end)
	}

	/// Splits rows at each prompt the user typed (main agent, not a subagent's prompt).
	static func turns(_ rows: [TranscriptRow]) -> [TranscriptTurn] {
		var turns: [TranscriptTurn] = []
		var current: [TranscriptRow] = []
		func close() {
			guard !current.isEmpty else { return }
			let startsWithPrompt = current.first?.isPrompt == true
			turns.append(TranscriptTurn(number: startsWithPrompt ? (turns.last?.number ?? 0) + 1 : 0, rows: current))
			current = []
		}
		for row in rows {
			if row.isPrompt { close() }
			current.append(row)
		}
		close()
		return turns
	}
}

extension TranscriptRow {
	var isPrompt: Bool {
		guard !isSidechain else { return false }
		switch kind {
		case .user, .userImage: return true
		default: return false
		}
	}

	var isActivity: Bool {
		switch kind {
		case .notice, .compactSummary: false
		default: true
		}
	}

	var isAssistantText: Bool {
		if case .assistant = kind { true } else { false }
	}
}
