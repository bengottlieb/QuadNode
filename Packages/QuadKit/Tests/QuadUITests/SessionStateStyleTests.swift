import SwiftUI
import Testing
import QuadSessions
@testable import QuadUI

/// One symbol and colour per session state, shared by lanes, phases and collections.
struct SessionStateStyleTests {
	@Test func everyStateHasItsOwnSymbol() {
		let symbols = SessionStateStyle.allCases.map(\.symbolName)
		#expect(Set(symbols).count == symbols.count)
		#expect(symbols.allSatisfy { !$0.isEmpty && !$0.hasSuffix(".fill") })
	}

	@Test func phasesTakeTheirLanesStyle() {
		#expect(SessionProcessStatus(phase: .waitingForYou).stateStyle == .needsYou)
		#expect(SessionProcessStatus(phase: .inFlight).stateStyle == .running)
		#expect(SessionProcessStatus(phase: .backgroundWork).stateStyle == .running)
		#expect(SessionProcessStatus(phase: .idle).stateStyle == .paused)
		#expect(SessionProcessStatus(phase: .inactive).stateStyle == .paused)
		#expect(SessionProcessStatus(phase: .stale).stateStyle == .crashed)
		#expect(SessionBoardStatus.allCases.map(\.style) == [.needsYou, .running, .unresolved, .paused, .done])
	}

	@Test func aStalledProcessThatStillHasAnOwnerIsStalled() throws {
		let status = try #require(DemoFixtures.processStatuses(now: .now)["demo-stalled"])
		#expect(status.stateStyle == .stalled)
		#expect(status.tint == .warning)
	}

	@Test func coloursFollowTheTable() {
		#expect(SessionBoardStatus.needsYou.tint == .needsYou)
		#expect(SessionBoardStatus.done.tint == .success)
		#expect(SessionStateStyle.crashed.color == .failure)
	}

	@Test func laneCollectionsShareTheLaneSymbols() {
		#expect(SmartCollection.needsYou.symbolName == SessionBoardStatus.needsYou.symbolName)
		#expect(SmartCollection.running.symbolName == SessionBoardStatus.running.symbolName)
		#expect(SmartCollection.unresolved.symbolName == SessionStateStyle.unresolved.symbolName)
		#expect(SmartCollection.done.symbolName == SessionBoardStatus.done.symbolName)
		#expect(SmartCollection.builtIn.allSatisfy { !$0.symbolName.isEmpty })
	}
}
