import Foundation

/// Maps dates to seconds along the timeline. Idle stretches between turns longer than `longestGap`
/// are shortened to `longestGap`, so a session spread over a day still shows its turns side by side.
struct TimelineAxis: Sendable, Hashable {
	static let longestGap: TimeInterval = 30

	let start: Date
	/// The real idle stretches that were shortened.
	let gaps: [DateInterval]
	let longestGap: TimeInterval
	/// Axis seconds from the first turn's start to the last turn's end.
	let length: TimeInterval

	init(turns: [DateInterval], longestGap: TimeInterval = Self.longestGap) {
		let sorted = turns.sorted { $0.start < $1.start }
		start = sorted.first?.start ?? .distantPast
		self.longestGap = longestGap
		var gaps: [DateInterval] = []
		var reached = sorted.first?.end ?? start
		for turn in sorted.dropFirst() {
			if turn.start.timeIntervalSince(reached) > longestGap { gaps.append(DateInterval(start: reached, end: turn.start)) }
			reached = max(reached, turn.end)
		}
		self.gaps = gaps
		length = Self.offset(reached, start: start, gaps: gaps, longestGap: longestGap)
	}

	/// Seconds along the axis; inside a shortened gap, time runs proportionally slower.
	func offset(_ date: Date) -> TimeInterval {
		Self.offset(date, start: start, gaps: gaps, longestGap: longestGap)
	}

	private static func offset(_ date: Date, start: Date, gaps: [DateInterval], longestGap: TimeInterval) -> TimeInterval {
		var seconds = date.timeIntervalSince(start)
		for gap in gaps where gap.start < date {
			let inside = min(date, gap.end).timeIntervalSince(gap.start)
			seconds -= inside * (1 - longestGap / gap.duration)
		}
		return seconds
	}
}
