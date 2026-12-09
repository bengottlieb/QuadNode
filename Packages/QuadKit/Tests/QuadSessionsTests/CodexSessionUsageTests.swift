import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// `SessionUsage(codexEntries:)`: times only, a turn from its first start to its last completion.
struct CodexSessionUsageTests {
	static func entry(turn: String, id: String, started: Double?, completed: Double?) -> JSONValue {
		CodexTranscriptLine.entry(item: .object(["id": .string(id), "type": .string("agentMessage")]), turnID: turn, startedAtMs: started, completedAtMs: completed)
	}

	@Test func sumsTurnTimes() {
		let usage = SessionUsage(codexEntries: [
			Self.entry(turn: "t1", id: "a", started: 1_000, completed: 3_000),
			Self.entry(turn: "t1", id: "b", started: 3_000, completed: 11_000),
			Self.entry(turn: "t2", id: "c", started: 20_000, completed: 25_000),
		])
		#expect(usage.turnCount == 2)
		#expect(usage.workingTime == 15)
		#expect(usage.span == 24)
		#expect(usage.tokens.total == 0)
		#expect(usage.estimatedCostUSD == nil)
	}

	@Test func noTimesHasNoSpan() {
		let usage = SessionUsage(codexEntries: [Self.entry(turn: "t1", id: "a", started: nil, completed: nil)])
		#expect(usage.span == nil)
		#expect(usage.workingTime == 0)
	}
}
