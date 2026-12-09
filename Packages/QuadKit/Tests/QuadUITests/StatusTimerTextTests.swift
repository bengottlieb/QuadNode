import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// The board card's timer line and the usage-limit label's wording.
struct StatusTimerTextTests {
	private let now = Date(timeIntervalSince1970: 2_000_000_000)

	@Test func timersReadInWholeMinutes() {
		#expect(StatusText.minutes(42) == "<1 min")
		#expect(StatusText.minutes(14 * 60 + 59) == "14 min")
		#expect(StatusText.minutes(2 * 3600) == "2 hr")
		#expect(StatusText.minutes(2 * 3600 + 5 * 60) == "2 hr 5 min")
		#expect(StatusText.minutes(-5) == "<1 min")
		#expect(StatusText.laneTimer(.waiting(since: now.addingTimeInterval(-14 * 60)), now: now) == "Waiting 14 min")
		#expect(StatusText.laneTimer(.running(since: now.addingTimeInterval(-6 * 60)), now: now) == "Running 6 min")
	}

	@Test func aUsageLimitWithoutAResetTimeSaysJustThat() {
		#expect(StatusText.usageLimit(.init(), now: now) == "Usage limit")
		#expect(StatusText.usageLimit(.init(resetsAt: now.addingTimeInterval(3600)), now: now).hasPrefix("Usage limit · resets "))
	}

	@Test func theDemoUsageLimitIsPausedNotNeedsYou() throws {
		let status = try #require(DemoFixtures.processStatuses(now: now)["demo-unguarded"])
		#expect(status.usageLimit(now: now) != nil)
		#expect(SessionBoardStatus(phase: status.phase) == .paused)
	}
}
