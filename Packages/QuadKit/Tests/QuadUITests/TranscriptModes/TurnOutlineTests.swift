import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TurnOutlineTests {
	@Test func oneRowPerTurnFromHistory() async throws {
		let outline = TurnOutline.outline(await TourRows.rows())
		#expect(outline.map(\.turn.number) == [1, 2, 3])
		#expect(outline.map(\.prompt) == ["The footer links on the about page are broken. Find out why.", "Fix them, and add a test.", "Check the other pages for the same problem."])
		#expect(outline[1].result == "Fixed: the footer now takes its links from `routes`, which gained `about` and `contact`. Added `Footer.test.tsx`; it passes.")
		#expect(outline.map(\.filesChanged) == [0, 3, 1])
		#expect(outline.map(\.toolCount) == [3, 6, 4])
		#expect(outline.map(\.duration) == [15, 56, 76], "first to last timestamp: disk has no turn durations")
		#expect(outline[0].stats == "3 tools · 15s · ↑18 ↓650")
		#expect(outline[1].id == outline[1].turn.rows.first?.id)
	}

	@Test func liveTurnUsesTheCLIsDurationAndCost() throws {
		var fold = TranscriptFold()
		fold.appendUserText(DemoFixtures.prompt)
		(DemoFixtures.messages(DemoFixtures.turnUntilApproval) + DemoFixtures.messages(DemoFixtures.turnAfterApproval)).forEach { fold.apply($0) }
		let turn = try #require(TurnOutline.outline(fold.items).last)
		#expect(turn.duration == 4.234)
		#expect(turn.filesChanged == 1)
		#expect(turn.result?.hasPrefix("Created `hello.txt`") == true)
		#expect(turn.stats.hasSuffix("$0.0056"))
	}

	@Test func rowsBeforeTheFirstPromptAreTurnZeroOnlyWhenTheyHoldMoreThanNotices() {
		let notice = TranscriptRow(id: "n", kind: .notice("Conversation compacted"))
		let summary = TranscriptRow(id: "s", kind: .compactSummary("Earlier: …"))
		let prompt = TourRows.prompt("p", "## Next\nmore", at: 0)
		#expect(TurnOutline.outline([notice, prompt]).map(\.turn.number) == [1])
		#expect(TurnOutline.outline([notice, summary, prompt]).map(\.turn.number) == [0, 1])
		#expect(TurnOutline.outline([prompt]).first?.prompt == "Next")
	}
}
