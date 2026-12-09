import Foundation

public extension SessionUsage {
	/// Usage of a whole transcript, every branch included (rewound turns were paid for too). Each API response counts
	/// once: its content blocks are separate entries sharing one `message.id`, and the last of them carries the final
	/// usage. A turn runs from a typed prompt to the last assistant entry before the next one. When the transcript has a
	/// `cost-state` line, the newest one's tokens and total replace the summed tokens (`CostState`).
	init(entries: [TranscriptEntry]) {
		var responses: [String: (model: String, usage: Usage)] = [:]
		var firstAt: Date?, lastAt: Date?
		var workingTime: TimeInterval = 0, turnCount = 0
		var turnStart: Date?, turnEnd: Date?
		var costState: CostState?
		func closeTurn() {
			if let turnStart, let turnEnd, turnEnd > turnStart { workingTime += turnEnd.timeIntervalSince(turnStart) }
		}
		for (index, entry) in entries.enumerated() {
			let date = entry.envelope?.date
			if let date {
				firstAt = min(firstAt ?? date, date)
				lastAt = max(lastAt ?? date, date)
			}
			switch entry {
			case .user(let message) where message.isTypedPrompt:
				closeTurn()
				turnCount += 1
				turnStart = date
				turnEnd = nil
			case .assistant(let message):
				if date != nil { turnEnd = date }
				guard let usage = message.message.usage else { continue }
				let id = message.message.id ?? message.envelope.uuid ?? "#\(index)"
				responses[id] = (message.message.model ?? "", usage)
			case .unknown(let unknown):
				costState = CostState(unknown) ?? costState
			default:
				continue
			}
		}
		closeTurn()
		var tokensByModel: [String: TokenCounts] = [:]
		for response in responses.values { tokensByModel[response.model, default: TokenCounts()].add(response.usage) }
		if let costState, !costState.tokensByModel.isEmpty { tokensByModel = costState.tokensByModel }
		self.init(tokensByModel: tokensByModel.filter { $0.value.total > 0 }, firstAt: firstAt, lastAt: lastAt, workingTime: workingTime, turnCount: turnCount, reportedCostUSD: costState?.totalCostUSD)
	}
}
