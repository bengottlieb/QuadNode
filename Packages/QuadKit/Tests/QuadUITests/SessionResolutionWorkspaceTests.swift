import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// The workspace's resolutions: running sessions, the newest session carrying a working copy's changes (kept current
/// as sessions are hidden or working copies resolve), other Macs' sessions by node and project, and the collection.
@MainActor struct SessionResolutionWorkspaceTests {
	typealias F = RemoteFixtures

	private func dirtyWorkspace() -> Workspace {
		let workspace = F.workspace(local: [F.local("old", cwd: "/repo/Sources", minutes: 30), F.local("new", cwd: "/repo", minutes: 5), F.local("elsewhere", cwd: "/other", minutes: 1)], nodes: [])
		workspace.workingCopies = ["/repo/Sources": "/repo", "/repo": "/repo", "/other": "/other"]
		workspace.workingCopyChanges = ["/repo": PendingChanges(hasUncommitted: true), "/other": PendingChanges()]
		return workspace
	}

	private func unresolved(_ workspace: Workspace) -> Set<String> {
		Set(workspace.sessions.filter { workspace.resolution(for: $0).isUnresolved }.map(\.id))
	}

	@Test func onlyTheNewestSessionInADirtyWorkingCopyIsUnresolved() throws {
		let workspace = dirtyWorkspace()
		#expect(unresolved(workspace) == ["new"])
		let new = try #require(workspace.session("new"))
		#expect(workspace.resolution(for: new).summary == "Unresolved: uncommitted changes")
		#expect(Set(workspace.filtered(SessionFilter(collection: .unresolved)).map(\.id)) == ["new"])
	}

	@Test func hidingTheNewestHandsTheChangesToTheNextNewest() throws {
		let workspace = dirtyWorkspace()
		#expect(unresolved(workspace) == ["new"])
		workspace.toggleHidden(try #require(workspace.session("new")))
		#expect(unresolved(workspace) == ["old"])
		workspace.workingCopyChanges["/repo"] = PendingChanges()
		#expect(unresolved(workspace).isEmpty)
	}

	@Test func archivedNewestDoesNotCarry() {
		var archived = F.local("archived", cwd: "/repo", minutes: 1)
		archived.isArchived = true
		let workspace = F.workspace(local: [archived, F.local("older", cwd: "/repo", minutes: 10)], nodes: [])
		workspace.workingCopies = ["/repo": "/repo"]
		workspace.workingCopyChanges = ["/repo": PendingChanges(unpushedCount: 2)]
		#expect(unresolved(workspace) == ["older"])
	}

	@Test func runningSessionIsUnresolvedWhateverItsWorkingCopy() throws {
		let workspace = dirtyWorkspace()
		workspace.processStatuses["old"] = SessionProcessStatus(phase: .inFlight, owner: .init(app: .quadNode, pid: nil))
		#expect(unresolved(workspace) == ["old", "new"])
		#expect(workspace.resolution(for: try #require(workspace.session("old"))).summary == "Unresolved: still running")
	}

	@Test func remoteSessionsShareTheirNodesProject() {
		var app = F.app
		app.pendingChanges = PendingChanges(unpushedCount: 1)
		let studio = F.node("studio", sessions: [F.session("a", minutes: 1), F.session("b", minutes: 9)], projects: [app])
		let laptop = F.node("laptop", sessions: [F.session("c", minutes: 20)], projects: [app])
		let workspace = F.workspace(local: [F.local("here", cwd: "/Users/them/App")], nodes: [studio, laptop])
		#expect(unresolved(workspace) == ["node:studio:a", "node:laptop:c"])
	}
}
