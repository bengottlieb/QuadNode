import Foundation
import Testing
@testable import QuadSessions

struct PhaseBoardTests {
	typealias Status = SessionBoardStatus

	@Test func phaseDecidesTheColumn() {
		#expect(Status(phase: .waitingForYou) == .needsYou)
		#expect(Status(phase: .inFlight) == .running && Status(phase: .backgroundWork) == .running)
		#expect([SessionPhase.idle, .inactive, .stale].allSatisfy { Status(phase: $0) == .paused })
	}

	@Test func theMonitorsPhaseOverridesTheListing() {
		let busyListing = Sample.session("a", owner: "busy")
		#expect(Status(busyListing, metadata: SessionMetadata(), activity: SessionActivity(phase: .idle)) == .paused)
		#expect(Status(busyListing, metadata: SessionMetadata(), activity: SessionActivity(phase: .stale)) == .paused)
		#expect(Status(busyListing, metadata: SessionMetadata(isDone: true), activity: SessionActivity(phase: .waitingForYou)) == .done)
		#expect(Status(Sample.session("b"), metadata: SessionMetadata(), activity: SessionActivity(phase: .backgroundWork)) == .running)
	}

	@Test func listedWaitingAndShellOwners() {
		#expect(Status(Sample.session("w", owner: "waiting"), metadata: SessionMetadata(), activity: .idle) == .needsYou)
		#expect(Status(Sample.session("s", owner: "shell"), metadata: SessionMetadata(), activity: .idle) == .running)
		#expect(SessionPhase(Sample.session("i", owner: "idle"), activity: .idle) == .idle)
		#expect(SessionPhase(Sample.session("n"), activity: .idle) == .inactive)
	}
}
