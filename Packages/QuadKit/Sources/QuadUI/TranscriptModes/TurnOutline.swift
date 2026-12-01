import Foundation
import QuadModels

/// One row of the Turn Outline: the prompt, the agent's last reply, and what the turn cost.
struct TurnOutline: Sendable, Hashable, Identifiable {
	let turn: TranscriptTurn
	/// The prompt's first line (empty for turn 0).
	let prompt: String
	/// The last main-agent text's first line.
	let result: String?
	/// Distinct files the turn's successful edits changed.
	let filesChanged: Int
	let toolCount: Int
	/// The CLI's duration when the turn ran here, else first to last timestamp.
	let duration: TimeInterval?
	let summary: TurnSummary?

	var id: String { turn.id }
	var isRunning: Bool { turn.rows.contains(where: \.isStreaming) || turn.toolCalls.contains { $0.result == nil } }

	init(_ turn: TranscriptTurn) {
		self.turn = turn
		prompt = turn.prompt.map(Self.firstLine) ?? ""
		result = turn.finalReply.map(Self.firstLine)
		filesChanged = Set(turn.toolCalls.filter { !$0.isError }.flatMap(\.diffs).map(\.path)).count
		toolCount = turn.toolCalls.count
		summary = turn.summary
		duration = summary?.durationMs.map { Double($0) / 1_000 } ?? turn.interval?.duration
	}

	/// Turn 0 is listed only when it holds more than notices (e.g. a compacted-history summary).
	static func outline(_ rows: [TranscriptRow]) -> [TurnOutline] {
		TranscriptTurn.turns(rows).filter { turn in
			turn.number > 0 || turn.rows.contains { if case .notice = $0.kind { false } else { true } }
		}.map(TurnOutline.init)
	}

	/// The first non-empty line, without Markdown heading or list markers.
	static func firstLine(_ text: String) -> String {
		let line = text.split(whereSeparator: \.isNewline).lazy.map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty } ?? ""
		return String(line.drop { "#*->` ".contains($0) })
	}
}

extension TurnOutline {
	/// e.g. `2 files · 7 tools · 1m 5s · $0.42` (tokens when there's no cost); missing parts are left out.
	var stats: String {
		var parts: [String] = []
		if filesChanged > 0 { parts.append(filesChanged == 1 ? "1 file" : "\(filesChanged) files") }
		if toolCount > 0 { parts.append(toolCount == 1 ? "1 tool" : "\(toolCount) tools") }
		if let duration, duration >= 0.1 { parts.append(TurnSummary.duration(Int(duration * 1_000))) }
		if let cost = summary?.costUSD, cost > 0 {
			parts.append(cost.formatted(.currency(code: "USD").precision(.fractionLength(2...4))))
		} else if let summary, let output = summary.outputTokens, output > 0 {
			parts.append("↑\(TurnSummary.compact(summary.inputTokens ?? 0)) ↓\(TurnSummary.compact(output))")
		}
		return parts.joined(separator: " · ")
	}
}
