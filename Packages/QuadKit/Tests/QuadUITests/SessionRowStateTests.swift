import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// A sidebar row's leading symbol follows its board lane, and its second line says why it needs you or what it's doing.
struct SessionRowStateTests {
	private let now = Date(timeIntervalSince1970: 2_000_000_000)

	private func status(_ id: String) throws -> SessionProcessStatus {
		try #require(DemoFixtures.processStatuses(now: now)[id])
	}

	@Test func theSymbolIsTheLanes() throws {
		#expect(SessionStateStyle(row: .needsYou, status: try status("demo-approve")) == .needsYou)
		#expect(SessionStateStyle(row: .running, status: try status("demo-live")) == .running)
		#expect(SessionStateStyle(row: .unresolved, status: try status("demo-flaky")) == .unresolved)
		#expect(SessionStateStyle(row: .paused, status: nil) == .paused)
		#expect(SessionStateStyle(row: .done, status: try status("demo-flaky")) == .done)
	}

	@Test func aStaleProcessShowsAsStalledOrCrashedUnlessDone() throws {
		#expect(SessionStateStyle(row: .paused, status: try status("demo-stalled")) == .stalled)
		#expect(SessionStateStyle(row: .unresolved, status: try status("demo-crashed")) == .crashed)
		#expect(SessionStateStyle(row: .done, status: try status("demo-crashed")) == .done)
	}

	@Test func theCaptionSaysWhyOrWhat() throws {
		#expect(StatusText.rowCaption(try status("demo-approve"), lane: .needsYou, reason: "Approve Bash", now: now) == "Approve Bash")
		#expect(StatusText.rowCaption(try status("demo-approve"), lane: .needsYou, reason: nil, now: now) != nil)
		#expect(StatusText.rowCaption(try status("demo-live"), lane: .running, reason: nil, now: now) == StatusText.activity(try status("demo-live"), now: now))
		#expect(StatusText.rowCaption(try status("demo-devserver"), lane: .running, reason: nil, now: now) != nil)
	}

	@Test func otherLanesHaveNoCaption() throws {
		for lane in [SessionBoardStatus.unresolved, .paused, .done] {
			#expect(StatusText.rowCaption(try status("demo-live"), lane: lane, reason: "Approve Bash", now: now) == nil)
		}
	}

	@Test func theSymbolsTooltipIsThePhaseElseTheLane() throws {
		#expect(StatusText.rowSymbolHelp(nil, lane: .done, now: now) == "Done")
		#expect(StatusText.rowSymbolHelp(try status("demo-live"), lane: .running, now: now).hasPrefix("Working · Bash 0:42\n"))
	}
}
