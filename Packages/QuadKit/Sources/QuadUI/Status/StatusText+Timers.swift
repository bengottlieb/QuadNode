import Foundation
import QuadSessions

extension StatusText {
	/// A board card's timer: just the duration ("14m"), since the lane says what it times.
	static func laneTimer(_ timer: SessionProcessStatus.LaneTimer, now: Date) -> String {
		switch timer {
		case .waiting(let since), .running(let since): CompactDuration.string(now.timeIntervalSince(since))
		}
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
