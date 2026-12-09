import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

@MainActor struct AutomationVisibilityTests {
	private struct History: CodexHistoryReading {
		let summaries: [SessionSummary]
		func sessions() async throws -> [SessionSummary] { summaries }
		func items(for rawID: String) async throws -> [TranscriptItem] { [] }
		func entries(for rawID: String) async throws -> [JSONValue] { [] }
	}

	@Test func visibilityAppliesAcrossBrowsingAndRefresh() async {
		let personal = SessionSummary(codexID: "personal", title: "Weekly report", modified: .now)
		var automation = SessionSummary(codexID: "automation", title: "Weekly summary", modified: .now)
		automation.isAutomation = true
		automation.pendingAsk = "Send?"
		let workspace = Workspace(store: DemoSessionStore(), codexHistory: History(summaries: [automation, personal]), projects: DemoFixtures.projects)
		workspace.metadata.togglePin(automation.id)
		workspace.metadata.setTags(["scheduled"], for: automation.id)
		await workspace.refreshCodexHistory()
		let filter = SessionFilter(collection: .pinned, searchText: "weekly")
		workspace.filter = filter
		#expect(workspace.sessions.map(\.id) == [personal.id])
		#expect(workspace.count(in: nil) == 1)
		#expect(workspace.count(in: .pinned) == 0)
		#expect(workspace.filterTags.isEmpty)
		#expect(workspace.sessionTree(filter).pinned.isEmpty)
		#expect(workspace.board().sessions(.needsYou).isEmpty)
		#expect(workspace.dockConstellation.badge == nil)
		#expect(SelectionMemory.restored(stored: automation.id, current: nil, sessions: workspace.sessions) == nil)

		workspace.showsAutomationSessions = true
		await workspace.refreshCodexHistory()
		#expect(workspace.filter == filter)
		#expect(workspace.count(in: nil) == 2)
		#expect(workspace.count(in: .pinned) == 1)
		#expect(workspace.filterTags == ["scheduled"])
		#expect(workspace.sessionTree(filter).pinned.map(\.id) == [automation.id])
		#expect(workspace.board().sessions(.needsYou).map(\.id) == [automation.id])
		#expect(workspace.dockConstellation.badge == "1")
		workspace.clearNarrowingFilter()
		#expect(workspace.showsAutomationSessions)
		workspace.select(automation)
		workspace.showsAutomationSessions = false
		#expect(workspace.selection == nil)
		workspace.select(personal)
		workspace.showsAutomationSessions = true
		workspace.showsAutomationSessions = false
		#expect(workspace.selectedSession == personal)
	}

	@Test func hidingTheStoredRowKeepsItsHostedSessionSelected() async throws {
		let workspace = Workspace(store: DemoSessionStore(), projects: DemoFixtures.projects)
		workspace.checksGuard = false
		await workspace.refresh()
		let index = try #require(workspace.allSessions.indices.first)
		workspace.allSessions[index].isAutomation = true
		let session = workspace.allSessions[index]
		let hosted = HostedSession(workingDirectory: nil, resumedSessionId: session.id)
		workspace.add(hosted)
		workspace.showsAutomationSessions = true
		workspace.selection = .session(session.id)
		workspace.showsAutomationSessions = false
		#expect(workspace.selection == .hosted(hosted.id))
		#expect(workspace.selectedHostedSession?.id == hosted.id)
	}

	@Test func visibilityStorageIsCompatibleWithExistingFilters() {
		let legacy = SidebarFilterStorage(stored: #"{"collection":"Pinned","tags":["bug"]}"#)
		#expect(!legacy.showsAutomationSessions)
		let filter = SessionFilter(collection: .pinned, tags: ["bug"])
		#expect(legacy.filter == filter)
		let saved = SidebarFilterStorage(filter, showsAutomationSessions: true)
		#expect(SidebarFilterStorage(stored: saved.stored) == saved)
	}
}
