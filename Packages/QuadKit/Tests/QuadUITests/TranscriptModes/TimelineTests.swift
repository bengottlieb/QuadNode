import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TimelineTests {
	@Test func lanesForTheMainAgentAndEachSubagent() async throws {
		let timeline = Timeline(await TourRows.rows())
		#expect(timeline.turns.map(\.duration) == [15, 56, 76])
		#expect(timeline.lanes.map(\.title) == ["Main", "Audit page links", "Check the sitemap"])
		#expect(timeline.lanes[0].spans.count == 11)
		#expect(timeline.lanes[1].spans.map(\.duration) == [41])
		#expect(timeline.lanes[2].spans.map(\.duration) == [27])
		let failed = try #require(timeline.lanes[0].spans.first { $0.isError })
		#expect(failed.title == "Ran npm test -- Footer" && failed.duration == 14 && failed.turnNumber == 2)
	}

	@Test func idleGapsBetweenTurnsAreShortened() async {
		let axis = Timeline(await TourRows.rows()).axis
		#expect(axis.gaps.map(\.duration) == [165, 2_644])
		#expect(axis.length == 15 + 30 + 56 + 30 + 76)
		#expect(axis.offset(TourRows.start.addingTimeInterval(180)) == 45)
		#expect(axis.offset(TourRows.start.addingTimeInterval(97.5)) == 30, "halfway through the first gap")
	}

	@Test func subagentToolCallsJoinTheRunningSubagentsLane() {
		let rows = [
			TourRows.prompt("p", "Go", at: 0),
			TourRows.tool("agent", "Agent", ["description": "Explore"], at: 1, finished: 20),
			TourRows.tool("inner", "Read", ["file_path": "/a"], at: 5, finished: 6, sidechain: true),
			TourRows.tool("late", "Grep", ["pattern": "x"], at: 30, finished: 31, sidechain: true),
		]
		let timeline = Timeline(rows)
		#expect(timeline.lanes.map { $0.spans.map(\.id) } == [["late"], ["agent", "inner"]])
		#expect(timeline.lanes[1].spans[0].kind == .subagent)
	}

	@Test func openCallsRunUntilNowOnlyWhileLive() {
		let rows = [TourRows.prompt("p", "Go", at: 0), TourRows.tool("b", "Bash", ["command": "sleep 9"], at: 2, finished: nil)]
		#expect(Timeline(rows).lanes[0].spans[0].duration == 0)
		let live = Timeline(rows, liveUntil: TourRows.start.addingTimeInterval(10))
		#expect(live.lanes[0].spans[0].duration == 8 && live.lanes[0].spans[0].isOpen)
		#expect(live.turns[0].duration == 10)
		#expect(Timeline([TranscriptRow(id: "x", kind: .user("no dates"))]).isEmpty)
	}
}
