import Foundation

/// A duration in its largest whole unit, for tight spaces like board cards: "42s", "5m", "1h", "2d" (rounded down;
/// a negative interval reads "0s").
enum CompactDuration {
	static func string(_ interval: TimeInterval) -> String {
		let seconds = max(0, Int(interval))
		switch seconds {
		case ..<60: return "\(seconds)s"
		case ..<3600: return "\(seconds / 60)m"
		case ..<86_400: return "\(seconds / 3600)h"
		default: return "\(seconds / 86_400)d"
		}
	}

	/// "4m ago": a past moment, kept distinct from a bare duration such as a lane timer beside it.
	static func ago(_ date: Date, now: Date) -> String {
		"\(string(now.timeIntervalSince(date))) ago"
	}
}
