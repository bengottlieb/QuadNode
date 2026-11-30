import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct SubagentAndProcessTests {
	typealias L = StatusLines

	static let twoAgents = [L.prompt("Go", at: 0), L.toolUse("toolu_a", "Agent", ["description": "sleeper one"], at: 1), L.toolUse("toolu_b", "Agent", ["description": "sleeper two"], at: 1.5)]

	@Test func openLaunchesAreActiveUnlessTheirMetaSaysFinished() throws {
		let metas = [SubagentMeta(agentId: "a1", toolUseId: "toolu_a", description: "Sleeper one", agentType: "general-purpose", requestShape: "foreground"), SubagentMeta(agentId: "a2", toolUseId: "toolu_b", isFinished: true)]
		let active = SubagentMeta.active(in: try L.fold(Self.twoAgents), metas: metas)
		#expect(active.map(\.id) == ["toolu_a"])
		#expect(active.first?.agentId == "a1" && active.first?.agentType == "general-purpose" && active.first?.description == "Sleeper one")
		#expect(SubagentMeta.active(in: try L.fold(Self.twoAgents), metas: []).map(\.description) == ["sleeper one", "sleeper two"])
	}

	@Test func backgroundAgentsAndTheirOwnActivity() throws {
		let lines = [L.toolUse("toolu_g", "Agent", ["description": "bg sleeper", "run_in_background": true], at: 2), L.toolResult("toolu_g", at: 2.1, output: ["status": "async_launched", "agentId": "a9"])]
		let tail = try L.fold([L.entry("user", 3, ["message": ["role": "user", "content": "Run sleep"]]), L.toolUse("toolu_s", "Bash", ["command": "sleep 15"], at: 4)], subagent: true)
		let active = SubagentMeta.active(in: try L.fold(lines), metas: [SubagentMeta(agentId: "a9", json: .object(["toolUseId": .string("toolu_g"), "agentType": .string("Explore")]))], tails: ["a9": tail])
		#expect(active.count == 1 && active.first?.isBackground == true && active.first?.agentType == "Explore")
		#expect(active.first?.tools.map(\.name) == ["Bash"] && active.first?.lastActivityAt == L.start.addingTimeInterval(4))
		let finished = SubagentMeta(agentId: "a9", json: .object(["finished": .bool(true)]))
		#expect(SubagentMeta.active(in: try L.fold(lines), metas: [finished]).isEmpty)
	}

	@Test func childProcessesAreCommandsOrServers() {
		let cliStart = L.start
		func sample(_ pid: Int32, _ parent: Int32, _ name: String, _ t: Double) -> ProcessSample { ProcessSample(pid: pid, parentPid: parent, name: name, startedAt: cliStart.addingTimeInterval(t)) }
		let samples = [
			sample(10, 1, "aihistorykit-mcp", 1), sample(11, 1, "sourcekit-lsp", 600), sample(12, 1, "sh", 2), sample(13, 12, "curl", 2),
			sample(20, 1, "zsh", 900), sample(21, 20, "xcodebuild", 901), sample(22, 21, "swift-frontend", 905), sample(23, 21, "swift-frontend", 906),
			sample(30, 99, "zsh", 900),
		]
		let children = ProcessTree.children(of: 1, rootStartedAt: cliStart, in: samples)
		#expect(children.map(\.pid) == [10, 11, 12, 20])
		#expect(children.map(\.kind) == [.server, .server, .server, .command])
		#expect(children.last?.descendants == ["xcodebuild", "swift-frontend"] && children.last?.displayName == "xcodebuild")
		#expect(ProcessTree.children(of: 1, rootStartedAt: nil, in: samples).first { $0.pid == 12 }?.kind == .command)
	}
}
