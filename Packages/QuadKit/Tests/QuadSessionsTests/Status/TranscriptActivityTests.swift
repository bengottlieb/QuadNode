import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct TranscriptActivityTests {
	typealias L = StatusLines

	@Test func anOpenToolCallIsTheCurrentActivity() throws {
		let activity = try L.fold([L.prompt("Run the tests", at: 0), L.toolUse("toolu_1", "Bash", ["command": "swift test", "description": "Run the tests"], at: 2)])
		guard case .tools(let tools) = activity.current else { Issue.record("expected tools"); return }
		#expect(tools.map(\.name) == ["Bash"])
		#expect(tools.first?.summary == "Run the tests")
		#expect(tools.first?.startedAt == L.start.addingTimeInterval(2))
		#expect(activity.turnStartedAt == L.start)
		#expect(activity.model == "claude-haiku-5-5")
		#expect(activity.contextTokens == 20_510)
	}

	@Test func theResultClosesItAndTheNextRequestStarts() throws {
		let activity = try L.fold([L.prompt("Go", at: 0), L.toolUse("toolu_1", "Read", ["file_path": "/a/b/Main.swift"], at: 1), L.toolResult("toolu_1", at: 3)])
		#expect(activity.openTools.isEmpty)
		#expect(activity.current == .requesting(since: L.start.addingTimeInterval(3)))
		let ended = try L.fold([L.prompt("Go", at: 0), L.text("Done.", at: 4), L.system("stop_hook_summary", at: 5)])
		#expect(ended.current == nil)
		#expect(try L.fold([L.prompt("Go", at: 0), L.text("Hi", at: 1)]).current == .writing(since: L.start.addingTimeInterval(1)))
	}

	@Test func parallelAgentCallsStayOpenUntilTheirResults() throws {
		let lines = [L.prompt("Go", at: 0), L.toolUse("toolu_a", "Agent", ["description": "sleeper one", "subagent_type": "general-purpose"], at: 1), L.toolUse("toolu_b", "Agent", ["description": "sleeper two"], at: 1.5)]
		#expect(try L.fold(lines).openTools.filter(\.isSubagent).map(\.summary) == ["sleeper one", "sleeper two"])
		#expect(try L.fold(lines + [L.toolResult("toolu_a", at: 18)]).openTools.map(\.id) == ["toolu_b"])
	}

	@Test func backgroundShellsAndAgentsRunUntilTheirNotification() throws {
		let shell = [L.toolUse("toolu_s", "Bash", ["command": "sleep 25", "run_in_background": true], at: 1), L.toolResult("toolu_s", at: 1.2, output: ["stdout": "", "backgroundTaskId": "bvp11hu9z"])]
		let agent = [L.toolUse("toolu_g", "Agent", ["description": "bg sleeper", "run_in_background": true], at: 2), L.toolResult("toolu_g", at: 2.1, output: ["isAsync": true, "status": "async_launched", "agentId": "a0195dd", "description": "bg sleeper"])]
		let started = try L.fold([L.prompt("Go", at: 0)] + shell + agent + [L.text("STARTED", at: 3), L.system("stop_hook_summary", at: 3.1)])
		#expect(started.backgroundTasks.map(\.id) == ["bvp11hu9z", "a0195dd"])
		#expect(started.backgroundTasks.map(\.kind) == [.shell, .agent])
		#expect(started.openTools.isEmpty && started.current == nil)
		let queued = try L.fold([L.prompt("Go", at: 0)] + shell + agent + [L.queuedNotification("bvp11hu9z")])
		#expect(queued.backgroundTasks.map(\.id) == ["a0195dd"])
		let notified = try L.fold([L.prompt("Go", at: 0)] + shell + agent + [L.entry("user", 20, ["message": ["role": "user", "content": L.notification("a0195dd")]])])
		#expect(notified.backgroundTasks.map(\.id) == ["bvp11hu9z"])
		#expect(notified.turnStartedAt == L.start.addingTimeInterval(20))
	}

	@Test func aTypedPromptClosesLeftoversOfAnInterruptedTurn() throws {
		let activity = try L.fold([L.prompt("Go", at: 0), L.toolUse("toolu_1", "Bash", ["command": "sleep 99"], at: 1), L.prompt("Stop that", at: 30)])
		#expect(activity.openTools.isEmpty)
		#expect(activity.turnStartedAt == L.start.addingTimeInterval(30))
	}

	@Test func compactionErrorsAndCost() throws {
		let error: [String: Any] = ["message": "Connection error.", "formatted": "Can't reach the API server", "rateLimits": NSNull()]
		let lines = [L.prompt("Go", at: 0), L.system("compact_boundary", at: 1), L.system("api_error", at: 2, ["error": error, "retryAttempt": 2, "maxRetries": 10]), TranscriptBuilder.metadata("cost-state", ["totalCostUSD": 1.25])]
		let activity = try L.fold(lines)
		#expect(activity.lastCompactionAt == L.start.addingTimeInterval(1))
		#expect(activity.apiError?.message == "Can't reach the API server")
		#expect(activity.apiError?.retryAttempt == 2 && activity.apiError?.isRateLimit == false)
		#expect(activity.costUSD == 1.25)
		#expect(try L.fold(lines + [L.text("Back", at: 9)]).apiError == nil)
	}

	@Test func subagentTranscriptsAreAllSidechain() throws {
		let lines = [L.entry("user", 0, ["message": ["role": "user", "content": "Run sleep"], "isSidechain": true]), L.entry("assistant", 1, ["message": ["id": "m", "role": "assistant", "content": [["type": "tool_use", "id": "toolu_x", "name": "Bash", "input": ["command": "sleep 15"]]]], "isSidechain": true])]
		#expect(try L.fold(lines).openTools.isEmpty)
		let subagent = try L.fold(lines, subagent: true)
		#expect(subagent.openTools.map(\.name) == ["Bash"])
		#expect(subagent.lastEntryAt == L.start.addingTimeInterval(1))
	}
}
