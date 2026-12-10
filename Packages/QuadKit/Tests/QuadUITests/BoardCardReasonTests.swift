import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// A board card's reason line says why the card is in its lane, then the lane timer.
struct BoardCardReasonTests {
	private let now = Date(timeIntervalSince1970: 2_000_000_000)

	private func status(_ id: String) throws -> SessionProcessStatus {
		try #require(DemoFixtures.processStatuses(now: now)[id])
	}

	private func reason(_ lane: SessionBoardStatus, _ id: String, attention: String? = nil, resolution: SessionResolution = .resolved) throws -> BoardCardReason {
		BoardCardReason(lane: lane, status: try status(id), attention: attention, resolution: resolution, now: now)
	}

	@Test func needsYouSaysWhyThenHowLongItWaited() throws {
		let approval = try reason(.needsYou, "demo-approve", attention: "Approve Write and 1 more")
		#expect(approval.text == "Approve Write and 1 more")
		#expect(approval.timer == "1m")
		let fallback = try reason(.needsYou, "demo-approve")
		#expect(fallback.text?.hasPrefix("Permission prompt for Write: Package.swift in ") == true)
		#expect(fallback.timer == "1m")
	}

	@Test func runningSaysWhatItDoes() throws {
		let working = try reason(.running, "demo-live")
		#expect(working.text == "Bash: Run the parser test suite")
		#expect(working.timer == "3m")
		let background = try reason(.running, "demo-devserver")
		#expect(background.text == "Background · Run the dev server")
		#expect(background.timer == nil)
		#expect(try reason(.running, "demo-stalled").text == "Stalled · Rate limited — retry 6 of 10")
	}

	@Test func unresolvedSaysWhatIsPending() throws {
		let both = SessionResolution(activity: nil, changes: PendingChanges(hasUncommitted: true, unpushedCount: 2))
		#expect(try reason(.unresolved, "demo-flaky", resolution: both).text == "Uncommitted changes and 2 unpushed commits")
		let unpushed = SessionResolution(activity: nil, changes: PendingChanges(unpushedCount: 1))
		#expect(try reason(.unresolved, "demo-flaky", resolution: unpushed).text == "1 unpushed commit")
		#expect(try reason(.unresolved, "demo-flaky", resolution: SessionResolution(activity: .turn)).text == "Still running")
		#expect(try reason(.unresolved, "demo-flaky").isEmpty)
	}

	@Test func pausedSaysSomethingOnlyWhenThereIsSomethingToSay() throws {
		#expect(try reason(.paused, "demo-unguarded").isEmpty)
		#expect(try reason(.paused, "demo-flaky").text == "Remote Control linked")
		#expect(try reason(.paused, "demo-crashed").text?.hasPrefix("Crashed · The ") == true)
		#expect(try reason(.paused, "demo-unguarded", attention: "Which branch?").text == "Which branch?")
	}

	@Test func doneSaysNothing() throws {
		#expect(try reason(.done, "demo-approve", attention: "Approve Write").isEmpty)
	}
}
