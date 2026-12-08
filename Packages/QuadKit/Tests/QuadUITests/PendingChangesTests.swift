import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// The workspace's per-working-copy pending changes: lookups, roll-ups and the Pending Changes collection.
@MainActor struct PendingChangesTests {
	private func demoWorkspace() async -> Workspace {
		let workspace = Workspace(store: DemoSessionStore(), metadata: SessionMetadataStore(entries: DemoFixtures.metadata(now: .now)), projects: DemoFixtures.projects)
		await workspace.refresh()
		await workspace.projectResolution?.value
		return workspace
	}

	@Test func collectionListsSessionsOfPendingWorkingCopies() async throws {
		let workspace = await demoWorkspace()
		let session = try #require(workspace.sessions.first { $0.cwd != nil })
		let cwd = try #require(session.cwd)
		#expect(workspace.count(in: .pendingChanges) == 0)
		workspace.workingCopies[cwd] = cwd
		workspace.workingCopyChanges[cwd] = PendingChanges()
		#expect(workspace.pendingChanges(for: session) == PendingChanges())
		#expect(workspace.count(in: .pendingChanges) == 0)
		workspace.workingCopyChanges[cwd] = PendingChanges(hasUncommitted: true)
		let sameCwd = workspace.sessions.filter { $0.cwd == cwd }.count
		#expect(workspace.count(in: .pendingChanges) == sameCwd)
		#expect(workspace.pendingChanges(of: workspace.sessions) == PendingChanges(hasUncommitted: true))
		#expect(workspace.pendingChanges(ofProject: workspace.project(for: session)) == PendingChanges(hasUncommitted: true))
	}

	@Test func worktreesRollUpWithoutDoubleCounting() async {
		let workspace = await demoWorkspace()
		let sessions = [("a", "/repo/Sources"), ("b", "/repo"), ("c", "/wt")].map { SessionSummary(id: $0.0, fileURL: URL(filePath: "/t/\($0.0).jsonl"), cwd: $0.1, modified: .now) }
		workspace.workingCopies = ["/repo/Sources": "/repo", "/repo": "/repo", "/wt": "/wt"]
		workspace.workingCopyChanges = ["/repo": PendingChanges(unpushedCount: 2), "/wt": PendingChanges(hasUncommitted: true, unpushedCount: 1)]
		#expect(workspace.pendingChanges(of: sessions) == PendingChanges(hasUncommitted: true, unpushedCount: 3))
		#expect(workspace.pendingChanges(of: Array(sessions.prefix(2))) == PendingChanges(unpushedCount: 2))
		#expect(workspace.pendingChanges(of: []) == nil)
	}
}
