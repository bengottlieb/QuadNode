import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// A board card's phase line leaves out what its lane already says.
struct BoardPhaseTextTests {
	private let now = Date(timeIntervalSince1970: 2_000_000_000)

	private func status(_ id: String) throws -> SessionProcessStatus {
		try #require(DemoFixtures.processStatuses(now: now)[id])
	}

	@Test func theLaneWordIsDropped() throws {
		#expect(StatusText.boardPhase(try status("demo-live"), in: .running, now: now) == nil)
		#expect(StatusText.boardPhase(try status("demo-flaky"), in: .paused, now: now) == nil)
		#expect(StatusText.boardPhase(try status("demo-approve"), in: .needsYou, now: now) == "Permission")
	}

	@Test func phasesThatAddInformationStay() throws {
		#expect(StatusText.boardPhase(try status("demo-devserver"), in: .running, now: now) == "Background")
		#expect(StatusText.boardPhase(try status("demo-stalled"), in: .running, now: now) == "Stalled")
		#expect(StatusText.boardPhase(try status("demo-crashed"), in: .paused, now: now) == "Crashed")
		#expect(StatusText.boardPhase(try status("demo-flaky"), in: .unresolved, now: now) == "Idle")
		#expect(StatusText.boardPhase(try status("demo-live"), in: .unresolved, now: now) == "Working · Bash 0:42")
	}

	@Test func theUnresolvedMarkIsLeftOffLanesThatSayIt() {
		#expect(SessionBoardStatus.allCases.filter(\.showsUnresolvedMark) == [.needsYou, .paused, .done])
	}
}
