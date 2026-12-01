import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// Whether the Dock tile animates, and its badge.
struct DockConstellationTests {
	@Test func nothingRelevantIsTheIdleIcon() {
		#expect(DockConstellation(phases: []) == .idle)
		#expect(DockConstellation(phases: [.inactive, .idle, .stale, .idle]) == .idle)
		#expect(!DockConstellation.idle.isWorking)
	}

	@Test func anyWorkingSessionMakesItWork() {
		#expect(DockConstellation(phases: [.idle, .inFlight]).isWorking)
		#expect(DockConstellation(phases: [.backgroundWork, .idle]).isWorking)
		#expect(!DockConstellation(phases: Array(repeating: .waitingForYou, count: 5)).isWorking)
	}

	@Test func badgeCountsNeedsYouRegardlessOfWorking() {
		#expect(DockConstellation(phases: [.waitingForYou]).badge == "1")
		#expect(DockConstellation(phases: Array(repeating: .waitingForYou, count: 5)).badge == "5")
		let busy = DockConstellation(phases: Array(repeating: .waitingForYou, count: 5) + [.inFlight])
		#expect(busy == DockConstellation(isWorking: true, badge: "5"))
		#expect(DockConstellation(phases: Array(repeating: .inFlight, count: 5)).badge == nil)
	}

	@MainActor @Test func badgeExcludesArchivedSessions() {
		let workspace = Workspace(store: DemoSessionStore())
		func session(_ id: String, archived: Bool) -> SessionSummary {
			var session = SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), modified: .now, pendingAsk: "Deploy?")
			session.isArchived = archived
			return session
		}
		workspace.sessions = [session("open", archived: false), session("archived", archived: true)]
		#expect(workspace.dockConstellation.badge == "1")
		workspace.sessions = [session("archived", archived: true)]
		#expect(workspace.dockConstellation.badge == nil)
	}

	@MainActor @Test func demoWorkspaceShowsWorkingAndWaiting() async {
		let workspace = Workspace.demo()
		await workspace.refresh()
		await workspace.refreshStatuses()
		let state = workspace.dockConstellation
		#expect(state.badge != nil)
		#expect(state.isWorking)
	}
}
