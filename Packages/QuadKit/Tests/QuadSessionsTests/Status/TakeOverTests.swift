import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct TakeOverTests {
	typealias R = SessionStatusRulesTests
	typealias L = StatusLines

	@Test func anIdleQuietOwnerOfAnotherAppCanBeTakenOver() throws {
		let status = try R.status(R.record("idle", statusAgo: 60), lines: R.quietTurn, processes: [ChildProcess(pid: 3, name: "aihistorykit-mcp", kind: .server)], modifiedAgo: 60)
		#expect(status.phase == .idle && status.canTakeOver)
	}

	@Test func notWhileAnythingCouldStillHappen() throws {
		#expect(try !R.status(R.record("idle", statusAgo: 2), lines: R.quietTurn).canTakeOver)
		#expect(try !R.status(R.record("idle"), lines: R.quietTurn, modifiedAgo: 1).canTakeOver)
		// An untimestamped metadata write (last-prompt, cost-state) leaves `modified` old but still counts.
		#expect(try !R.status(R.record("idle"), lines: R.quietTurn, modifiedAgo: 60, writtenAgo: 1).canTakeOver)
		#expect(try !R.status(R.record("idle"), lines: R.quietTurn, quadNode: true).canTakeOver)
		#expect(try !R.status(R.record("busy"), lines: R.quietTurn).canTakeOver)
		#expect(try !R.status(R.record("shell"), lines: R.quietTurn).canTakeOver)
		#expect(try !R.status(R.record("waiting", waitingFor: "dialog open"), lines: R.quietTurn).canTakeOver)
		#expect(try !R.status(R.record("idle"), lines: R.quietTurn, processes: [R.command]).canTakeOver)
		#expect(try !R.status(R.record("idle"), lines: R.quietTurn, subagents: [.init(id: "toolu_a", isBackground: true)]).canTakeOver)
		#expect(try !R.status(R.record("idle"), alive: false, lines: R.quietTurn).canTakeOver)
		var noStatusTime = try R.status(R.record("idle"), lines: R.quietTurn)
		noStatusTime.owner?.statusSince = nil
		#expect(!SessionStatusRules.canTakeOver(noStatusTime, now: R.now))
	}
}
