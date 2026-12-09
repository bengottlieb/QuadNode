import Foundation
import Testing
@testable import QuadSessions

struct LaneTimerTests {
	let start = Date(timeIntervalSince1970: 1_800_000_000)

	@Test func needsYouUsesTheOwnersSwitchToWaitingElseTheLastActivity() {
		var status = SessionProcessStatus(phase: .waitingForYou, owner: .init(app: .desktop, pid: 1, status: "waiting", statusSince: start))
		status.lastActivityAt = start.addingTimeInterval(-30)
		#expect(status.laneTimer(in: .needsYou) == .waiting(since: start))
		status.owner?.status = "idle"
		#expect(status.laneTimer(in: .needsYou) == .waiting(since: start.addingTimeInterval(-30)))
		status.owner = nil
		#expect(status.laneTimer(in: .needsYou) == .waiting(since: start.addingTimeInterval(-30)))
		status.lastActivityAt = nil
		#expect(status.laneTimer(in: .needsYou) == nil)
	}

	@Test func runningUsesTheTurnStartOnlyWhileATurnRuns() {
		var status = SessionProcessStatus(phase: .inFlight)
		status.turnStartedAt = start
		#expect(status.laneTimer(in: .running) == .running(since: start))
		status.phase = .backgroundWork
		#expect(status.laneTimer(in: .running) == nil)
		status.phase = .inFlight
		status.turnStartedAt = nil
		#expect(status.laneTimer(in: .running) == nil)
	}

	@Test func otherLanesAndPhasesHaveNoTimer() {
		var status = SessionProcessStatus(phase: .idle)
		status.turnStartedAt = start
		status.lastActivityAt = start
		for lane in [SessionBoardStatus.paused, .unresolved, .done, .needsYou, .running] {
			#expect(status.laneTimer(in: lane) == nil)
		}
	}
}
