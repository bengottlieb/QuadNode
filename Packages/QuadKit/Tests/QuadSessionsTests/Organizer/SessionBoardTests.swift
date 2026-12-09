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

	@Test func anUnansweredAskNeedsYouUnlessBusyDoneOrStale() {
		let day = 1_440.0
		func status(_ session: SessionSummary, _ metadata: SessionMetadata = SessionMetadata(), _ activity: SessionActivity = .idle) -> Status {
			Status(session, metadata: metadata, activity: activity, now: Sample.now)
		}
		#expect(status(Sample.session("a", minutes: 60, ask: "Deploy?")) == .needsYou)
		#expect(status(Sample.session("b", minutes: 60, owner: "idle", ask: "Deploy?")) == .needsYou)
		#expect(status(Sample.session("c", minutes: 60, owner: "busy", ask: "Deploy?")) == .running)
		#expect(status(Sample.session("d", minutes: 60, ask: "Deploy?"), SessionMetadata(), SessionActivity(isBusy: true)) == .running)
		#expect(status(Sample.session("e", minutes: 60, ask: "Deploy?"), SessionMetadata(isDone: true)) == .done)
		#expect(status(Sample.session("f", minutes: 13 * day, ask: "Deploy?")) == .needsYou)
		#expect(status(Sample.session("g", minutes: 15 * day, ask: "Deploy?")) == .paused)
	}

	@Test func scratchSessionsStayOffPausedOnly() {
		let sessions = [
			Sample.session("scratch-paused", cwd: "/tmp/x", minutes: 10),
			Sample.session("scratch-asked", cwd: "/tmp/y", minutes: 10, ask: "Deploy?"),
			Sample.session("scratch-running", cwd: "/tmp/z", minutes: 10, owner: "busy"),
			Sample.session("scratch-done", cwd: "/tmp/w", minutes: 10),
			Sample.session("repo-paused", minutes: 10),
		]
		let metadata = { (session: SessionSummary) in SessionMetadata(isDone: session.id == "scratch-done") }
		let board = SessionBoard(sessions: sessions, now: Sample.now, metadata: metadata, activity: { _ in .idle }, isScratch: { Sample.project($0) == .scratch })
		#expect(board.sessions(.paused).map(\.id) == ["repo-paused"])
		#expect(board.sessions(.needsYou).map(\.id) == ["scratch-asked"])
		#expect(board.sessions(.running).map(\.id) == ["scratch-running"])
		#expect(board.sessions(.done).map(\.id) == ["scratch-done"])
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
			Sample.session("asked", minutes: 2 * day, owner: "idle", ask: "Deploy?"),
			Sample.session("asked-long-ago", minutes: 20 * day, ask: "Deploy?"),
		]
		let metadata: [String: SessionMetadata] = [
			"done-recently": SessionMetadata(isDone: true, doneAt: Sample.now - 6 * 86_400),
			"done-long-ago": SessionMetadata(isDone: true, doneAt: Sample.now - 8 * 86_400),
			"done-no-date": SessionMetadata(isDone: true),
		]
		let board = SessionBoard(sessions: sessions, now: Sample.now, metadata: { metadata[$0.id] ?? SessionMetadata() }, activity: { $0.id == "waiting" ? SessionActivity(needsAttention: true) : .idle })
		#expect(board.columns.map(\.status) == Status.allCases)
		#expect(board.sessions(.needsYou).map(\.id) == ["waiting", "asked"])
		#expect(board.sessions(.running).map(\.id) == ["stale-running"])
		#expect(board.sessions(.paused).map(\.id) == ["recent"])
		#expect(board.sessions(.done).map(\.id) == ["done-no-date", "done-recently"])
	}

	@Test func unresolvedLaneTakesOnlyWouldBePausedSessions() {
		let day = 1_440.0
		let sessions = [
			Sample.session("paused", minutes: 10),
			Sample.session("unresolved", minutes: 20),
			Sample.session("unresolved-old", minutes: 30 * day),
			Sample.session("unresolved-scratch", cwd: "/tmp/x", minutes: 40),
			Sample.session("unresolved-running", minutes: 50, owner: "busy"),
			Sample.session("unresolved-asked", minutes: 60, ask: "Deploy?"),
			Sample.session("unresolved-done", minutes: 70),
		]
		let metadata = { (session: SessionSummary) in SessionMetadata(isDone: session.id == "unresolved-done") }
		let board = SessionBoard(sessions: sessions, now: Sample.now, metadata: metadata, activity: { _ in .idle }, isScratch: { Sample.project($0) == .scratch }, isUnresolved: { $0.id.hasPrefix("unresolved") })
		#expect(board.columns.map(\.status) == [.needsYou, .running, .unresolved, .paused, .done])
		#expect(board.sessions(.unresolved).map(\.id) == ["unresolved", "unresolved-scratch", "unresolved-old"])
		#expect(board.sessions(.paused).map(\.id) == ["paused"])
		#expect(board.sessions(.running).map(\.id) == ["unresolved-running"])
		#expect(board.sessions(.needsYou).map(\.id) == ["unresolved-asked"])
		#expect(board.sessions(.done).map(\.id) == ["unresolved-done"])
	}
}
