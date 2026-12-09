import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// The menu bar item's sessions and counts come from the board's Needs You and Running lanes.
@MainActor struct MenuBarSummaryTests {
	typealias F = RemoteFixtures

	private func remote(_ id: String, node: String, phase: SessionPhase) -> SessionSummary {
		let snapshot = F.node(node, sessions: [F.session(id, phase: phase)]).snapshot
		let info = RemoteSession(node: snapshot.node, isConnected: true, receivedAt: .now, session: snapshot.sessions[0], project: F.app)
		return SessionSummary(remote: info)
	}

	private func board(_ phases: [(SessionSummary, SessionPhase)]) -> SessionBoard {
		let byID = Dictionary(uniqueKeysWithValues: phases.map { ($0.0.id, $0.1) })
		return SessionBoard(sessions: phases.map(\.0), metadata: { _ in SessionMetadata() }, activity: { SessionActivity(phase: byID[$0.id]) })
	}

	@Test func needsYouIsTheBoardsLaneOnEveryMac() {
		let local = F.local("here")
		let away = remote("wait", node: "studio", phase: .waitingForYou)
		let summary = MenuBarSummary(board: board([(local, .waitingForYou), (away, .waitingForYou), (F.local("idle"), .idle)]))
		#expect(Set(summary.needsYou.map(\.id)) == [local.id, away.id])
		#expect(summary.count == 2)
		#expect(summary.running.isEmpty)
		#expect(!summary.isEmpty)
	}

	@Test func runningIsCountedPerMacThisMacFirst() {
		let sessions: [(SessionSummary, SessionPhase)] = [
			(remote("a", node: "studio", phase: .inFlight), .inFlight),
			(remote("b", node: "studio", phase: .backgroundWork), .backgroundWork),
			(remote("c", node: "air", phase: .inFlight), .inFlight),
			(F.local("here"), .inFlight),
		]
		let running = MenuBarSummary(board: board(sessions)).running
		#expect(running.map(\.name) == [MenuBarSummary.thisMacName, "Air", "Studio"])
		#expect(running.map(\.count) == [1, 1, 2])
		#expect(running.first?.nodeID == nil)
	}

	@Test func nothingNeedingYouOrRunningIsEmpty() {
		let summary = MenuBarSummary(board: board([(F.local("idle"), .idle), (F.local("gone"), .inactive)]))
		#expect(summary.isEmpty)
		#expect(summary.count == 0)
	}

	@Test func workspaceSummaryMatchesTheBoard() {
		var asking = F.local("asking")
		asking.pendingAsk = "Deploy?"
		let node = F.node(sessions: [F.session("wait", phase: .waitingForYou), F.session("work", phase: .inFlight)])
		let workspace = F.workspace(local: [asking, F.local("quiet")], nodes: [node])
		let summary = workspace.menuBarSummary()
		#expect(summary.needsYou.map(\.id) == workspace.board().sessions(.needsYou).map(\.id))
		#expect(summary.count == 2)
		#expect(summary.running == [MenuBarSummary.RunningMac(nodeID: "studio", name: "Studio", count: 1)])
		#expect(workspace.menuBarReason(for: asking) == "Deploy?")
	}

	@Test func shownByDefault() {
		#expect(ShowsMenuBarItemSetting.defaultValue)
	}
}
