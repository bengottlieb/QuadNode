import Foundation
import Testing
@testable import QuadUI

/// Board cards' compact durations: the largest whole unit, rounded down.
struct CompactDurationTests {
	@Test(arguments: [
		(0.0, "0s"), (42, "42s"), (59, "59s"), (5 * 60, "5m"), (59 * 60 + 59, "59m"),
		(3600, "1h"), (23 * 3600 + 59 * 60, "23h"), (2 * 86_400 + 5 * 3600, "2d"), (-5, "0s"),
	] as [(TimeInterval, String)])
	func durations(interval: TimeInterval, expected: String) {
		#expect(CompactDuration.string(interval) == expected)
	}

	@Test func agoMarksAPastMoment() {
		let now = Date(timeIntervalSince1970: 2_000_000_000)
		#expect(CompactDuration.ago(now.addingTimeInterval(-4 * 60), now: now) == "4m ago")
	}
}
