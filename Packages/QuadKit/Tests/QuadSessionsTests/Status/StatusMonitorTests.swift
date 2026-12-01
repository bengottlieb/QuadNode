import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// The monitor over a fake `~/.claude`: this test process stands in for the live owner.
struct StatusMonitorTests {
	typealias L = StatusLines

	static func writeRecord(_ fake: FakeClaudeDirectory, pid: Int32, status: String, statusAgo: Double = 60) throws {
		let started = (ProcessInspector.sample(pid)?.startedAt ?? .now).addingTimeInterval(1).timeIntervalSince1970 * 1000
		let json: [String: Any] = ["pid": pid, "sessionId": "live", "kind": "interactive", "entrypoint": "cli", "status": status, "startedAt": started, "updatedAt": Date.now.timeIntervalSince1970 * 1000, "statusUpdatedAt": (Date.now.timeIntervalSince1970 - statusAgo) * 1000]
		try Data(TranscriptBuilder.line(json).utf8).write(to: fake.root.appending(path: "sessions/\(pid).json"))
	}

	@Test func busySecondaryOwnerBlocksAnIdlePrimary() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let past = Date.now.addingTimeInterval(-60)
		try fake.writeTranscript("live", lines: [L.prompt("Go", at: past.timeIntervalSince(L.start))], modified: past)
		try Self.writeRecord(fake, pid: getpid(), status: "idle")
		let monitor = SessionStatusMonitor(sessionsDirectory: fake.root.appending(path: "sessions"))
		let sessions = try await fake.store.sessions()
		#expect(await monitor.statuses(for: sessions)["live"]?.canTakeOver == true)
		try Self.writeRecord(fake, pid: getppid(), status: "busy")
		try Self.writeRecord(fake, pid: getpid(), status: "idle")
		let statuses = await monitor.statuses(for: sessions)
		let live = try #require(statuses["live"])
		#expect(!live.canTakeOver)
		#expect(Set(([live.owner].compactMap { $0 } + live.otherOwners).compactMap(\.pid)) == [getpid(), getppid()])
	}

	@Test func followsALiveSessionWithSubagents() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let pid = getpid()
		let now = Date.now.timeIntervalSince(L.start)
		let url = try fake.writeTranscript("live", lines: [L.prompt("Go", at: now - 30), L.toolUse("toolu_a", "Agent", ["description": "sleeper one"], at: now - 20), L.toolUse("toolu_b", "Agent", ["description": "sleeper two"], at: now - 19)])
		let subagents = url.deletingPathExtension().appending(path: "subagents")
		try FileManager.default.createDirectory(at: subagents, withIntermediateDirectories: true)
		try Data(#"{"agentType":"general-purpose","description":"sleeper one","toolUseId":"toolu_a"}"#.utf8).write(to: subagents.appending(path: "agent-a1.meta.json"))
		let subagentLines = [L.entry("user", now - 19, ["message": ["role": "user", "content": "Run sleep"], "isSidechain": true]), L.entry("assistant", now - 18, ["message": ["id": "m", "role": "assistant", "content": [["type": "tool_use", "id": "toolu_s", "name": "Bash", "input": ["command": "sleep 15"]]]], "isSidechain": true])]
		try Data((subagentLines.joined(separator: "\n") + "\n").utf8).write(to: subagents.appending(path: "agent-a1.jsonl"))
		try Self.writeRecord(fake, pid: pid, status: "busy")
		try fake.writeLiveRecord(pid: 999_999, sessionId: "crashed")
		try fake.writeTranscript("crashed", lines: [L.prompt("Go", at: 0)])
		try fake.writeTranscript("stored", lines: [L.prompt("Go", at: 0)])

		let monitor = SessionStatusMonitor(sessionsDirectory: fake.root.appending(path: "sessions"))
		let sessions = try await fake.store.sessions()
		let statuses = await monitor.statuses(for: sessions)
		#expect(Set(statuses.keys) == ["live", "crashed"])
		#expect(statuses["crashed"]?.phase == .stale)
		let live = try #require(statuses["live"])
		#expect(live.phase == .inFlight && live.owner?.pid == pid && live.owner?.app == .terminal)
		#expect(live.subagents.map(\.description) == ["sleeper one", "sleeper two"])
		#expect(live.subagents.first?.tools.map(\.name) == ["Bash"])

		try append([L.toolResult("toolu_a", at: now - 12), L.toolResult("toolu_b", at: now - 12), L.text("DONE", at: now - 11), L.system("stop_hook_summary", at: now - 11)].joined(separator: "\n") + "\n", to: url)
		try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-30)], ofItemAtPath: url.path)
		try Self.writeRecord(fake, pid: pid, status: "idle", statusAgo: 30)
		let later = await monitor.statuses(for: try await fake.store.sessions())
		let idle = try #require(later["live"])
		#expect(idle.subagents.isEmpty && idle.current == nil)
		#expect(idle.phase == .idle && idle.canTakeOver)
	}
}
