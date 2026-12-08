import Foundation
import QuadModels
import Testing
@testable import QuadSessions

struct NodeSnapshotBuildingTests {
	let node = NodeInfo(id: "node-1", name: "Studio", appVersion: "1.0")

	/// `/r/App` and `/r/AppCopy` are two checkouts of one remote; others go through `ProjectIdentityResolver`'s non-repo rules.
	static func project(_ summary: SessionSummary) -> (ProjectKey, ProjectIdentity) {
		let key = Sample.project(summary)
		if key.kind == .repo { return (key, .remote("github.com/owner/app")) }
		return (key, ProjectIdentityResolver().identity(for: key))
	}

	func build(_ sessions: [SessionSummary], status: (SessionSummary) -> SessionProcessStatus = { _ in SessionProcessStatus(phase: .inactive) }, limit: Int = NodeSnapshot.defaultSessionLimit) -> NodeSnapshot {
		NodeSnapshot(node: node, sessions: sessions, status: status, project: Self.project, now: Sample.now, limit: limit)
	}

	@Test func sortsNewestFirstThenByIdAndCaps() {
		let sessions = [Sample.session("b", minutes: 5), Sample.session("c", minutes: 1), Sample.session("a", minutes: 5), Sample.session("d", minutes: 9)]
		#expect(build(sessions).sessions.map(\.id) == ["c", "a", "b", "d"])
		#expect(build(sessions, limit: 2).sessions.map(\.id) == ["c", "a"])
		#expect(build(sessions.reversed()) == build(sessions))
		#expect(build(sessions).generatedAt == Sample.now && build(sessions).node == node && build(sessions).version == 2)
	}

	@Test func dropsHiddenSessionsAndKeepsAutomation() {
		var hidden = Sample.session("hidden", cwd: "/elsewhere/Secret")
		hidden.isHidden = true
		var automation = Sample.session("auto")
		automation.isAutomation = true
		let snapshot = build([hidden, automation])
		#expect(snapshot.sessions.map(\.id) == ["auto"])
		#expect(snapshot.sessions[0].isAutomation)
		#expect(snapshot.projects.map(\.displayName) == ["App"])
	}

	@Test func projectsAreTheDistinctProjectsOfIncludedSessionsSortedById() {
		let sessions = [Sample.session("1", cwd: "/r/AppCopy"), Sample.session("2", cwd: "/r/App/Sources"), Sample.session("3", cwd: "/tmp/x"), Sample.session("4", cwd: "/home/Notes"), Sample.session("5", cwd: nil, minutes: 60)]
		let snapshot = build(sessions)
		#expect(snapshot.projects.map(\.id) == ["folder:Notes", "folder:Unknown%20folder", "remote:github.com/owner/app", "scratch"])
		#expect(snapshot.projects.first { $0.identity == .remote("github.com/owner/app") }?.path == "/r/App")
		#expect(snapshot.sessions.map(\.project) == ["remote:github.com/owner/app", "remote:github.com/owner/app", "scratch", "folder:Notes", "folder:Unknown%20folder"])
		#expect(build(Array(sessions.prefix(1)), limit: 1).projects.map(\.path) == ["/r/AppCopy"])
	}

	@Test func mapsSummaryAndStatusFieldsAndLeavesOutLocalOnes() throws {
		var summary = Sample.session("s", branch: "main", title: "Title", cost: 2.5, owner: "busy", ask: "Ship?")
		summary.lastPrompt = "go"
		summary.isArchived = true
		summary.desktopHostSessionIds = ["host-1"]
		var status = SessionProcessStatus(phase: .waitingForYou, owner: .init(app: .desktop, pid: 4242, version: "2.1"))
		status.waitingReason = "permission prompt"
		status.turnStartedAt = Sample.now - 30
		status.lastActivityAt = Sample.now - 2
		status.model = "opus"
		status.contextTokens = 1234
		status.current = .writing(since: nil)
		status.subagents = [.init(id: "t1"), .init(id: "t2")]
		status.backgroundTasks = [.init(id: "b1", kind: .shell)]
		status.cpuPercent = 99
		status.canTakeOver = true
		let session = try #require(build([summary], status: { _ in status }).sessions.first)
		#expect(session.id == "s" && session.rawID == "s" && session.provider == "claude" && session.project == "remote:github.com/owner/app")
		#expect(session.title == "Title" && session.lastPrompt == "go" && session.gitBranch == "main" && session.costUSD == 2.5 && session.pendingAsk == "Ship?")
		#expect(session.cwd == "/r/App" && session.modified == Sample.now && !session.isAutomation)
		#expect(session.phase == "waitingForYou" && session.waitingReason == "permission prompt" && session.ownerApp == "desktop")
		#expect(session.turnStartedAt == Sample.now - 30 && session.lastActivityAt == Sample.now - 2)
		#expect(session.model == "opus" && session.contextTokens == 1234 && session.activity == "Writing…")
		#expect(session.subagentCount == 2 && session.backgroundTaskCount == 1)

		let json = String(decoding: try build([summary], status: { _ in status }).encoded(), as: UTF8.self)
		for local in ["4242", "host-1", "isArchived", "isHidden", "canTakeOver", "cpu", "fileURL", "/dev/null", "pid"] {
			#expect(!json.contains(local), "\(local) leaked")
		}
	}

	@Test func codexProviderAndNoOwner() throws {
		let codex = SessionSummary(codexID: "x", cwd: "/r/App", modified: Sample.now)
		let session = try #require(build([codex]).sessions.first)
		#expect(session.id == "codex:x" && session.rawID == "x" && session.provider == "codex")
		#expect(session.phase == "inactive" && session.ownerApp == nil && session.activity == nil)
	}

	@Test func activityLineForEachCurrentActivity() {
		typealias Tool = SessionProcessStatus.ToolActivity
		#expect(SessionProcessStatus.CurrentActivity.requesting(since: nil).line == "Waiting for the model…")
		#expect(SessionProcessStatus.CurrentActivity.thinking(since: nil).line == "Thinking…")
		#expect(SessionProcessStatus.CurrentActivity.writing(since: nil).line == "Writing…")
		let agent = Tool(id: "1", name: "Agent", summary: "Explore the code")
		let bash = Tool(id: "2", name: "Bash", summary: "Run tests")
		#expect(SessionProcessStatus.CurrentActivity.tools([agent, bash]).line == "Bash: Run tests")
		#expect(SessionProcessStatus.CurrentActivity.tools([agent]).line == "Agent: Explore the code")
		#expect(SessionProcessStatus.CurrentActivity.tools([Tool(id: "3", name: "Read")]).line == "Read")
		#expect(SessionProcessStatus.CurrentActivity.tools([]).line == nil)
	}

	@Test func projectsCarryTheirPendingChangesMergedAcrossCheckouts() {
		let sessions = [Sample.session("1", cwd: "/r/AppCopy"), Sample.session("2", cwd: "/r/App"), Sample.session("3", cwd: "/home/Notes")]
		let changes: [String: PendingChanges] = ["/r/App": PendingChanges(unpushedCount: 2), "/r/AppCopy": PendingChanges(hasUncommitted: true, unpushedCount: 1)]
		let snapshot = NodeSnapshot(node: node, sessions: sessions, status: { _ in SessionProcessStatus(phase: .inactive) }, project: Self.project, pendingChanges: { changes[$0.rootPath] }, now: Sample.now)
		let app = snapshot.projects.first { $0.id == ProjectIdentity.remote("github.com/owner/app").id }
		#expect(app?.pendingChanges == PendingChanges(hasUncommitted: true, unpushedCount: 3))
		#expect(snapshot.projects.first { $0.displayName == "Notes" }?.pendingChanges == nil)
		#expect(build(sessions).projects.allSatisfy { $0.pendingChanges == nil })
	}
}
