import Foundation
import QuadSessions

#if DEBUG
	/// `-demo` process statuses, one per phase: a busy terminal session running a Bash tool with two subagents, an idle
	/// desktop session that can be continued in QuadNode, an idle terminal session the guard doesn't protect yet, a
	/// permission prompt, background work, a stalled and a crashed owner, and the demo hosted session also open in a terminal.
	extension DemoFixtures {
		typealias Status = SessionProcessStatus

		static func processStatuses(now: Date) -> [String: SessionProcessStatus] {
			func ago(_ seconds: TimeInterval) -> Date { now.addingTimeInterval(-seconds) }
			func owner(_ app: Status.App, _ pid: Int32, _ status: String, since: TimeInterval, waitingFor: String? = nil, remote: Bool = false, guarded: Bool = true) -> Status.Owner {
				Status.Owner(app: app, pid: pid, version: "2.1.332", isRemoteControlled: remote, status: status, waitingFor: waitingFor, statusSince: ago(since), isGuarded: guarded)
			}
			let mcp = ChildProcess(pid: 4301, name: "aihistorykit-mcp", kind: .server, startedAt: ago(3_600))

			var working = Status(phase: .inFlight, owner: owner(.terminal, 4242, "busy", since: 190))
			working.turnStartedAt = ago(190)
			working.lastActivityAt = ago(2)
			working.current = .tools([Status.ToolActivity(id: "toolu_demo_bash", name: "Bash", summary: "Run the parser test suite", startedAt: ago(42))])
			working.subagents = [
				Status.SubagentActivity(id: "toolu_demo_a1", agentId: "a1", description: "Find parser call sites", agentType: "Explore", startedAt: ago(120), lastActivityAt: ago(3), tools: [Status.ToolActivity(id: "t1", name: "Grep", summary: "parse\\(", startedAt: ago(3))]),
				Status.SubagentActivity(id: "toolu_demo_a2", agentId: "a2", description: "Review the tokenizer edge cases", agentType: "general-purpose", startedAt: ago(95), lastActivityAt: ago(11), tools: []),
			]
			working.processes = [mcp, ChildProcess(pid: 4310, name: "zsh", kind: .command, startedAt: ago(42), descendants: ["swift-build", "swift-frontend"])]
			working.cpuPercent = 34
			working.model = "claude-opus-5-5"
			working.costUSD = 0.42
			working.contextTokens = 84_000

			var idle = Status(phase: .idle, owner: owner(.desktop, 4243, "idle", since: 3_600, remote: true))
			idle.turnStartedAt = ago(4_000)
			idle.lastActivityAt = ago(3_600)
			idle.processes = [mcp]
			idle.model = "claude-opus-5-5"
			idle.costUSD = 0.66
			idle.canTakeOver = true

			var unguarded = Status(phase: .idle, owner: owner(.terminal, 4248, "idle", since: 7_200, guarded: false))
			unguarded.lastActivityAt = ago(7_200)
			unguarded.model = "claude-opus-5-5"
			unguarded.costUSD = 0.09
			unguarded.canTakeOver = true
			// Its last turn ended on a usage limit that resets in two hours.
			unguarded.apiError = Status.APIErrorState(message: "You've hit your limit · resets soon", isRateLimit: true, at: ago(7_200), resetsAt: now.addingTimeInterval(7_200))

			// The demo hosted session, also open in a terminal (shows "Also open in Terminal" in the hosted session).
			let alsoOpen = Status(phase: .idle, owner: owner(.terminal, 4249, "idle", since: 600))

			var approve = Status(phase: .waitingForYou, owner: owner(.desktop, 4244, "waiting", since: 75, waitingFor: "permission prompt"))
			approve.waitingReason = "permission prompt"
			approve.turnStartedAt = ago(240)
			approve.lastActivityAt = ago(75)
			approve.current = .tools([Status.ToolActivity(id: "toolu_demo_write", name: "Write", summary: "Package.swift", startedAt: ago(75))])
			approve.costUSD = 0.18

			var background = Status(phase: .backgroundWork, owner: owner(.terminal, 4245, "shell", since: 100))
			background.lastActivityAt = ago(100)
			background.backgroundTasks = [Status.BackgroundTask(id: "bdemo1", kind: .shell, summary: "Run the dev server", startedAt: ago(110))]
			background.processes = [ChildProcess(pid: 4320, name: "zsh", kind: .command, startedAt: ago(110), descendants: ["node"])]
			background.costUSD = 0.27

			var stalled = Status(phase: .stale, owner: owner(.terminal, 4246, "busy", since: 1_400))
			stalled.turnStartedAt = ago(1_400)
			stalled.lastActivityAt = ago(1_320)
			stalled.current = .requesting(since: ago(1_320))
			stalled.apiError = Status.APIErrorState(message: "Rate limited — retrying", isRateLimit: true, retryAttempt: 6, maxRetries: 10, at: ago(1_320))
			stalled.cpuPercent = 0

			var crashed = Status(phase: .stale)
			crashed.staleOwner = owner(.desktop, 4247, "busy", since: 5_400)
			crashed.lastActivityAt = ago(5_400)

			return ["demo-live": working, "demo-flaky": idle, "demo-unguarded": unguarded, renameSessionId: alsoOpen, "demo-approve": approve, "demo-devserver": background, "demo-stalled": stalled, "demo-crashed": crashed]
		}
	}
#endif
