import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// The board card's lane timer and the usage-limit label's wording.
struct StatusTimerTextTests {
	private let now = Date(timeIntervalSince1970: 2_000_000_000)

	@Test func laneTimersAreJustTheDuration() {
		#expect(StatusText.laneTimer(.waiting(since: now.addingTimeInterval(-14 * 60)), now: now) == "14m")
		#expect(StatusText.laneTimer(.running(since: now.addingTimeInterval(-6 * 60)), now: now) == "6m")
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
