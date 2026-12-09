import Foundation
import QuadModels

public extension SessionUsage {
	/// Usage of a Codex session from its history entries (`CodexTranscriptLine` shape). The app server's history items
	/// carry no token counts, only start and completion times, so this has turns and times only; a turn runs from its
	/// first item's start to its last item's completion.
	init(codexEntries entries: [JSONValue]) {
		var order: [String] = []
		var turns: [String: (start: Date?, end: Date?)] = [:]
		for entry in entries {
			guard let turn = entry["turnId"]?.stringValue else { continue }
			let start = entry["startedAtMs"]?.doubleValue.map { Date(timeIntervalSince1970: $0 / 1000) }
			let end = (entry["completedAtMs"]?.doubleValue).map { Date(timeIntervalSince1970: $0 / 1000) } ?? start
			if turns[turn] == nil { order.append(turn) }
			var times = turns[turn] ?? (nil, nil)
			if let start { times.start = min(times.start ?? start, start) }
			if let end { times.end = max(times.end ?? end, end) }
			turns[turn] = times
		}
		let times = order.compactMap { turns[$0] }
		let working = times.reduce(0.0) { sum, turn in
			guard let start = turn.start, let end = turn.end, end > start else { return sum }
			return sum + end.timeIntervalSince(start)
		}
		self.init(firstAt: times.compactMap(\.start).min(), lastAt: times.compactMap(\.end).max(), workingTime: working, turnCount: times.count)
	}
}
