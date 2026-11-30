import Foundation
import Testing
@testable import QuadSessions

struct SessionBoardTests {
	typealias Status = SessionBoardStatus

	@Test func statusRulesInPriorityOrder() {
		let stored = Sample.session("s")
		let done = SessionMetadata(isDone: true)
		let busy = SessionActivity(isBusy: true)
		let waiting = SessionActivity(isBusy: true, needsAttention: true)
		#expect(Status(stored, metadata: done, activity: waiting) == .done)
		#expect(Status(stored, metadata: SessionMetadata(), activity: waiting) == .needsYou)
		#expect(Status(stored, metadata: SessionMetadata(), activity: busy) == .running)
		#expect(Status(stored, metadata: SessionMetadata(), activity: .idle) == .paused)
	}

	@Test func liveOwnerStatusDecidesRunningOrPaused() {
		#expect(Status(Sample.session("a", owner: "busy"), metadata: SessionMetadata(), activity: .idle) == .running)
		#expect(Status(Sample.session("b", owner: "idle"), metadata: SessionMetadata(), activity: .idle) == .paused)
		#expect(Status(Sample.session("c", owner: ""), metadata: SessionMetadata(), activity: .idle) == .running)
		#expect(Status(Sample.session("d", owner: "idle"), metadata: SessionMetadata(), activity: SessionActivity(needsAttention: true)) == .needsYou)
	}

	@Test func boardWindowsAndColumns() {
		let day = 1_440.0
		let sessions = [
			Sample.session("recent", minutes: 60),
			Sample.session("stale", minutes: 15 * day),
			Sample.session("stale-running", minutes: 30 * day, owner: "busy"),
			Sample.session("done-recently", minutes: 20 * day),
			Sample.session("done-long-ago", minutes: 20 * day),
			Sample.session("done-no-date", minutes: 2 * day),
			Sample.session("waiting", minutes: 5),
		]
		let metadata: [String: SessionMetadata] = [
			"done-recently": SessionMetadata(isDone: true, doneAt: Sample.now - 6 * 86_400),
			"done-long-ago": SessionMetadata(isDone: true, doneAt: Sample.now - 8 * 86_400),
			"done-no-date": SessionMetadata(isDone: true),
		]
		let board = SessionBoard(sessions: sessions, now: Sample.now, metadata: { metadata[$0.id] ?? SessionMetadata() }, activity: { $0.id == "waiting" ? SessionActivity(needsAttention: true) : .idle })
		#expect(board.columns.map(\.status) == Status.allCases)
		#expect(board.sessions(.needsYou).map(\.id) == ["waiting"])
		#expect(board.sessions(.running).map(\.id) == ["stale-running"])
		#expect(board.sessions(.paused).map(\.id) == ["recent"])
		#expect(board.sessions(.done).map(\.id) == ["done-no-date", "done-recently"])
	}
}
