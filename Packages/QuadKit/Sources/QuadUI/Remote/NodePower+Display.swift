import Foundation
import QuadModels

extension NodePower {
	/// One short line for another Mac's power: "Asleep since 3:15 PM" (with the date when it wasn't today), "On battery",
	/// both, or nil while it's awake on AC power.
	func statusText(now: Date = .now, calendar: Calendar = .current) -> String? {
		guard let asleepSince else { return isOnBattery ? "On battery" : nil }
		let day: Date.FormatStyle.DateStyle = calendar.isDate(asleepSince, inSameDayAs: now) ? .omitted : .abbreviated
		let asleep = "Asleep since \(asleepSince.formatted(date: day, time: .shortened))"
		return isOnBattery ? "\(asleep), on battery" : asleep
	}
}
