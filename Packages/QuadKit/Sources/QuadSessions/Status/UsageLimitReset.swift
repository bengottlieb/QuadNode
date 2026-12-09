import Foundation

/// When a usage limit resets, read conservatively from the error text the CLI writes: an epoch after `|`
/// ("Claude AI usage limit reached|1800003600"), an ISO 8601 date-time, or a clock time after "resets"
/// ("resets 3pm", "resets at 3:30 pm (Europe/London)"). Anything else, or a time not within a week after the error, is nil.
public enum UsageLimitReset {
	/// The longest a limit is believed to last; a parsed time further out is treated as a misread.
	static let horizon: TimeInterval = 8 * 24 * 3600

	public static func date(in text: String, after date: Date, timeZone: TimeZone = .current) -> Date? {
		let found = epoch(in: text) ?? iso8601(in: text) ?? clockTime(in: text, after: date, timeZone: timeZone)
		guard let found, found > date, found.timeIntervalSince(date) <= horizon else { return nil }
		return found
	}

	static func epoch(in text: String) -> Date? {
		guard let match = text.firstMatch(of: /\|(\d{10})(?!\d)/) else { return nil }
		return TimeInterval(match.1).map { Date(timeIntervalSince1970: $0) }
	}

	static func iso8601(in text: String) -> Date? {
		guard let match = text.firstMatch(of: /\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})/) else { return nil }
		let string = String(match.0)
		return (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string)) ?? (try? Date.ISO8601FormatStyle().parse(string))
	}

	/// "resets 3pm" / "resets at 3:30 pm", with an optional "(Area/City)" time zone: the first such time after `date`.
	static func clockTime(in text: String, after date: Date, timeZone: TimeZone) -> Date? {
		let pattern = /resets\s+(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s?([ap]m)(?:\s*\(([A-Za-z_]+(?:\/[A-Za-z_+\-]+)+)\))?(?![A-Za-z0-9])/.ignoresCase()
		guard let match = text.firstMatch(of: pattern), let hour12 = Int(match.1), (1...12).contains(hour12) else { return nil }
		let minute = match.2.flatMap { Int($0) } ?? 0
		guard minute < 60 else { return nil }
		var zone = timeZone
		if let name = match.4 {
			guard let named = TimeZone(identifier: String(name)) else { return nil }
			zone = named
		}
		let hour = hour12 % 12 + (match.3.lowercased() == "pm" ? 12 : 0)
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = zone
		return calendar.nextDate(after: date, matching: DateComponents(hour: hour, minute: minute, second: 0), matchingPolicy: .nextTime)
	}
}
