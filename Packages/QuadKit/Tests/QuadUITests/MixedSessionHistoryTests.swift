import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

@MainActor struct MixedSessionHistoryTests {
	private actor History: CodexHistoryReading {
		let summary: SessionSummary
		var failListing = false
		var listingCount = 0
		var requestedIDs: [String] = []

		init(matching session: SessionSummary) {
			summary = SessionSummary(codexID: session.id, cwd: session.cwd, title: "Second provider", modified: session.modified.addingTimeInterval(1), gitBranch: session.gitBranch)
		}

		func sessions() throws -> [SessionSummary] {
			listingCount += 1
			if failListing { throw CocoaError(.fileReadUnknown) }
			return [summary]
		}

		func setUnavailable() { failListing = true }

		func items(for rawID: String) -> [TranscriptItem] {
			requestedIDs.append(rawID)
			return [TranscriptItem(id: "prompt", kind: .userText("Question")), TranscriptItem(id: "reply", kind: .assistantText("Answer"))]
		}

		func entries(for rawID: String) -> [JSONValue] { [] }
	}

	@Test func mergesRestoresAndRefreshesSourcesIndependently() async throws {
		let store = DemoSessionStore()
		let local = try #require(try await store.sessions().first)
		let history = History(matching: local)
		let stored = history.summary
		let workspace = Workspace(store: store, codexHistory: history, projects: DemoFixtures.projects)
		workspace.checksGuard = false

		await workspace.refresh()
		#expect(SelectionMemory.restored(stored: stored.id, current: nil, sessions: workspace.sessions) == nil)
		await workspace.refreshCodexHistory()
		await workspace.projectResolution?.value
		let project = try #require(workspace.sessionTree().projects.first { $0.key == workspace.project(for: local) })
		let branch = try #require(project.branches.first { $0.branch == local.gitBranch })
		#expect(branch.sessions.contains { $0.id == local.id && $0.provider == .claude })
		#expect(branch.sessions.contains { $0.id == stored.id && $0.provider == .codex })
		#expect(local.id == local.rawID && stored.rawID == local.id && stored.id != local.id)
		#expect(SelectionMemory.restored(stored: stored.id, current: nil, sessions: workspace.sessions) == .session(stored.id))
		workspace.metadata.togglePin(stored.id)
		#expect(!workspace.metadata.metadata(for: local.id).isPinned)

		await workspace.refresh()
		#expect(await history.listingCount == 1)
		await history.setUnavailable()
		await workspace.refreshCodexHistory()
		#expect(workspace.codexHistoryError != nil)
		#expect(workspace.sessions.contains { $0.id == local.id })
		#expect(workspace.sessions.contains { $0.id == stored.id })
	}

	@Test func selectedHistoryReadsRawIDWithoutHostingOrOpeningDesktopSession() async throws {
		let store = DemoSessionStore()
		let local = try #require(try await store.sessions().first)
		let history = History(matching: local)
		let session = history.summary
		let workspace = Workspace(store: store, codexHistory: history)
		workspace.checksGuard = false
		await workspace.refreshCodexHistory()
		workspace.select(session)
		#expect(workspace.selectedSession?.id == session.id)
		let model = TranscriptModel(session: session, store: store, codexHistory: history)
		await model.load()
		#expect(model.error == nil)
		#expect(model.fold.items.map(\.kind) == [.user("Question"), .assistant("Answer", isStreaming: false)])
		#expect(await history.requestedIDs == [local.rawID])
		#expect(workspace.takeOverBlocker(for: session) == .historyOnly)
		#expect(!workspace.canContinue(session))
		workspace.desktopSessions[session.rawID] = [.init(desktopId: "local_collision")]
		#expect(workspace.desktopSessionID(for: session) == nil)
		#if os(macOS)
			await workspace.resume(session, fork: false)
			await workspace.resume(session, fork: true)
			await workspace.takeOver(session)
			#expect(workspace.hostedSessions.isEmpty)
		#endif
	}
}
