import SwiftUI

/// "Last seen …" elapsed time: under 4 hours SwiftUI's own relative style ("2 hr, 5 min", "42 sec"); from 4 hours on
/// only the largest unit ("16 hr", "2 days"). Callers sit in a `TimelineView(.everyMinute)` so the hour stays current.
enum ElapsedText {
	static let coarseThreshold: TimeInterval = 4 * 3600

	static func text(since date: Date, now: Date) -> Text {
		if let coarse = coarse(now.timeIntervalSince(date)) { return Text(coarse) }
		return Text(date, style: .relative)
	}

	/// The single-unit string at 4 hours or more, truncated to whole hours (whole days from 24 hours); nil below that.
	static func coarse(_ elapsed: TimeInterval) -> String? {
		guard elapsed >= coarseThreshold else { return nil }
		let hours = Int(elapsed / 3600)
		let whole: Duration = hours >= 24 ? .seconds(hours / 24 * 86400) : .seconds(hours * 3600)
		return whole.formatted(.units(allowed: [.days, .hours], width: .abbreviated, maximumUnitCount: 1))
	}
}
