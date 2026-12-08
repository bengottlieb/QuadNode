import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct SessionStatusRulesTests {
	typealias L = StatusLines
	static let now = L.start.addingTimeInterval(600)

	static func record(_ status: String?, waitingFor: String? = nil, statusAgo: Double = 60, entrypoint: String = "claude-desktop", startedAgo: Double = 3_600) -> LiveSessionRecord {
		var json: [String: Any] = ["pid": 4242, "sessionId": "s", "kind": "interactive", "entrypoint": entrypoint, "version": "2.1.332", "startedAt": (now.timeIntervalSince1970 - startedAgo) * 1000, "statusUpdatedAt": (now.timeIntervalSince1970 - statusAgo) * 1000, "bridgeSessionId": "session_01x"]
		if let status { json["status"] = status }
		if let waitingFor { json["waitingFor"] = waitingFor }
		return try! JSONLines.decode(LiveSessionRecord.self, from: TranscriptBuilder.line(json))
	}

	static func status(_ record: LiveSessionRecord?, alive: Bool = true, lines: [String] = [], processes: [ChildProcess] = [], cpu: Double? = nil, ask: String? = nil, modifiedAgo: Double = 120, writtenAgo: Double? = nil, quadNode: Bool = false, subagents: [SessionProcessStatus.SubagentActivity] = []) throws -> SessionProcessStatus {
		let summary = SessionSummary(id: "s", fileURL: URL(filePath: "/dev/null"), modified: now - modifiedAgo, owner: alive ? record : nil, pendingAsk: ask)
		var input = SessionStatusInput(summary: summary, record: record, isOwnerAlive: alive, isOwnedByQuadNode: quadNode, transcript: try L.fold(lines), subagents: subagents, processes: processes, cpuPercent: cpu, now: now)
		input.transcriptWrittenAt = now - (writtenAgo ?? modifiedAgo)
		return SessionStatusRules.status(input)
	}

	static let quietTurn = [L.prompt("Go", at: 0), L.text("Done", at: 10), L.system("stop_hook_summary", at: 11)]
	static let command = ChildProcess(pid: 9, name: "zsh", kind: .command, descendants: ["sleep"])

	@Test func noRecordIsInactiveUnlessAnAskWaits() throws {
		#expect(try Self.status(nil, alive: false).phase == .inactive)
		let asked = try Self.status(nil, alive: false, ask: "Push?")
		#expect(asked.phase == .waitingForYou && asked.waitingReason == "Push?")
	}

	@Test func aDeadOwnerIsStale() throws {
		let status = try Self.status(Self.record("busy"), alive: false)
		#expect(status.phase == .stale && status.owner == nil)
		#expect(status.staleOwner?.pid == 4242 && status.staleOwner?.app == .desktop)
		#expect(!status.canTakeOver)
	}

	@Test func ownerDetails() throws {
		let owner = try Self.status(Self.record("idle", entrypoint: "cli")).owner
		#expect(owner?.app == .terminal && owner?.version == "2.1.332" && owner?.isRemoteControlled == true)
		#expect(SessionProcessStatus.App(kind: "interactive", entrypoint: "sdk-cli") == .sdk)
		#expect(SessionProcessStatus.App(kind: "bg", entrypoint: "cli") == .background)
		#expect(try Self.status(Self.record("idle"), quadNode: true).owner?.app == .quadNode)
	}

	@Test func waitingIsWaitingForYouWithTheReason() throws {
		let lines = [L.prompt("Go", at: 0), L.toolUse("toolu_w", "Write", ["file_path": "/x/hello.txt"], at: 5)]
		let status = try Self.status(Self.record("waiting", waitingFor: "permission prompt"), lines: lines)
		#expect(status.phase == .waitingForYou && status.waitingReason == "permission prompt")
		guard case .tools(let tools) = status.current else { Issue.record("expected the pending tool"); return }
		#expect(tools.first?.summary == "hello.txt")
	}

	@Test func busyIsInFlightWithTheCurrentTool() throws {
		let lines = [L.prompt("Go", at: 500), L.toolUse("toolu_1", "Bash", ["command": "sleep 30"], at: 560)]
		let status = try Self.status(Self.record("busy"), lines: lines, processes: [Self.command])
		#expect(status.phase == .inFlight)
		#expect(status.turnDuration(now: Self.now) == 100)
		#expect(status.runningCommands.map(\.displayName) == ["sleep"])
		#expect(try Self.status(Self.record(nil), lines: lines).phase == .inFlight)
	}

	@Test func aBusyOwnerWithNoSignOfLifeIsStalled() throws {
		let old = [L.prompt("Go", at: -1_000)]
		#expect(try Self.status(Self.record("busy"), lines: old, cpu: 0.1, modifiedAgo: 1_600).phase == .stale)
		#expect(try Self.status(Self.record("busy"), lines: old, cpu: 30, modifiedAgo: 1_600).phase == .inFlight)
		#expect(try Self.status(Self.record("busy"), lines: old, processes: [Self.command], modifiedAgo: 1_600).phase == .inFlight)
		let agent = SessionProcessStatus.SubagentActivity(id: "toolu_a", lastActivityAt: Self.now - 5)
		#expect(try Self.status(Self.record("busy"), lines: old, modifiedAgo: 1_600, subagents: [agent]).phase == .inFlight)
	}

	@Test func idleWithBackgroundWorkIsntIdle() throws {
		let shell = [L.toolUse("toolu_s", "Bash", ["command": "sleep 25", "run_in_background": true], at: 1), L.toolResult("toolu_s", at: 1.2, output: ["backgroundTaskId": "b1"])]
		let status = try Self.status(Self.record("idle", startedAgo: 900), lines: [L.prompt("Go", at: 0)] + shell + Self.quietTurn.dropFirst(), modifiedAgo: 300)
		#expect(status.phase == .backgroundWork && status.backgroundTasks.map(\.id) == ["b1"])
		#expect(!status.canTakeOver)
		#expect(try Self.status(Self.record("idle"), lines: Self.quietTurn, processes: [Self.command]).phase == .backgroundWork)
		#expect(try Self.status(Self.record("shell"), lines: Self.quietTurn).phase == .backgroundWork)
		let previousProcess = try Self.status(Self.record("idle", startedAgo: 60), lines: [L.prompt("Go", at: 0)] + shell)
		#expect(previousProcess.phase == .idle && previousProcess.backgroundTasks.isEmpty)
	}

	@Test func busyAfterTheTurnEndedWithABackgroundAgentIsBackgroundWork() throws {
		let agent = [L.toolUse("toolu_g", "Agent", ["description": "bg", "run_in_background": true], at: 1), L.toolResult("toolu_g", at: 1.1, output: ["status": "async_launched", "agentId": "a9"])]
		let ended = [L.prompt("Go", at: 0)] + agent + [L.text("Launched", at: 2), L.system("stop_hook_summary", at: 2.1)]
		let running = SessionProcessStatus.SubagentActivity(id: "toolu_g", agentId: "a9", isBackground: true)
		#expect(try Self.status(Self.record("busy", startedAgo: 900), lines: ended, subagents: [running]).phase == .backgroundWork)
		#expect(try Self.status(Self.record("busy", startedAgo: 900), lines: ended + [L.prompt("Next", at: 5)], subagents: [running]).phase == .inFlight)
	}

	/// The ask's turn is over, so another Mac's answer (a box's choice) may continue the session in QuadNode; a
	/// permission prompt (registry `waiting`) still blocks (`TakeOverTests`).
	@Test func idleWithAnUnansweredAskWaitsForYouAndCanBeTakenOverToAnswerIt() throws {
		let status = try Self.status(Self.record("idle", statusAgo: 60), lines: Self.quietTurn, ask: "Push these commits?")
		#expect(status.phase == .waitingForYou && status.waitingReason == "Push these commits?" && status.canTakeOver)
		#expect(try !Self.status(Self.record("idle", statusAgo: 2), lines: Self.quietTurn, ask: "Push these commits?").canTakeOver, "still only once quiet")
	}
}
