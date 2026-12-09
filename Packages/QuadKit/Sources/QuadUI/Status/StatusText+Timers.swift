import Foundation
import QuadSessions

extension StatusText {
	/// A board card's timer line: "Waiting 14 min", "Running 1 hr 5 min".
	static func laneTimer(_ timer: SessionProcessStatus.LaneTimer, now: Date) -> String {
		switch timer {
		case .waiting(let since): "Waiting \(minutes(now.timeIntervalSince(since)))"
		case .running(let since): "Running \(minutes(now.timeIntervalSince(since)))"
		}
	}

	/// "<1 min", "14 min", "2 hr 5 min" (whole minutes, rounded down).
	static func minutes(_ interval: TimeInterval) -> String {
		let total = max(0, Int(interval)) / 60
		if total == 0 { return "<1 min" }
		let (hours, minutes) = (total / 60, total % 60)
		if hours == 0 { return "\(minutes) min" }
		return minutes == 0 ? "\(hours) hr" : "\(hours) hr \(minutes) min"
	}

	/// "Usage limit", or with its reset time: "Usage limit · resets 3:00 PM" (the weekday too when it isn't today).
	static func usageLimit(_ limit: SessionProcessStatus.UsageLimit, now: Date) -> String {
		guard let resetsAt = limit.resetsAt else { return "Usage limit" }
		return "Usage limit · resets \(usageLimitReset(resetsAt, now: now))"
	}

	/// "3:00 PM", or "Thu 3:00 PM" when it isn't today.
	static func usageLimitReset(_ date: Date, now: Date) -> String {
		let style: Date.FormatStyle = Calendar.current.isDate(date, inSameDayAs: now) ? .dateTime.hour().minute() : .dateTime.weekday(.abbreviated).hour().minute()
		return date.formatted(style)
	}
}
