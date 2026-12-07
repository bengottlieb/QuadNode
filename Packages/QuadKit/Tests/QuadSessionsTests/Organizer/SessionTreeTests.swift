import Foundation
import Testing
@testable import QuadSessions

struct SessionTreeTests {
	@Test func groupsByProjectThenBranchNewestFirst() {
		let sessions = [
			Sample.session("app-main-old", cwd: "/r/App", branch: "main", minutes: 300),
			Sample.session("scratch", cwd: "/tmp/x", minutes: 0),
			Sample.session("web-main", cwd: "/r/Web", branch: "main", minutes: 20),
			Sample.session("app-feature", cwd: "/r/App/Sources", branch: "feature", minutes: 10),
			Sample.session("app-main-new", cwd: "/r/App", branch: "main", minutes: 30),
			Sample.session("app-nobranch", cwd: "/r/App", minutes: 400),
			Sample.session("notes", cwd: "/Users/me/Notes", minutes: 50),
			Sample.session("nocwd", cwd: nil, minutes: 60),
		]
		let tree = SessionTree(sessions: sessions, project: Sample.project)
		#expect(tree.projects.map(\.key.displayName) == ["App", "Web", "Notes", "Unknown folder", "Scratch"])
		let app = tree.projects[0]
		#expect(app.count == 4)
		#expect(app.newest == Sample.now - 600)
		#expect(app.branches.map(\.name) == ["feature", "main", "No branch"])
		#expect(app.branches[1].sessions.map(\.id) == ["app-main-new", "app-main-old"])
		#expect(app.branches[1].count == 2)
		#expect(app.branches[2].branch == nil)
		#expect(Set(tree.projects.flatMap(\.branches).map(\.id)).count == 7)
		#expect(tree.pinned.isEmpty)
	}

	@Test func pinnedSessionsAreListedOnTopAndStayInTheTree() {
		let sessions = [Sample.session("a", minutes: 5), Sample.session("b", minutes: 1), Sample.session("c", minutes: 3)]
		let tree = SessionTree(sessions: sessions, project: Sample.project) { $0.id != "b" }
		#expect(tree.pinned.map(\.id) == ["c", "a"])
		#expect(tree.projects.first?.branches.first?.sessions.map(\.id) == ["b", "c", "a"])
	}

	/// A cwd groups under a provisional folder key until its repository is resolved. The project and its branches keep their
	/// ids across that, or the sidebar list rebuilds the section mid-launch (and can be left drawing stale rows).
	@Test func idsSurviveResolvingTheRepository() {
		let sessions = [Sample.session("a", branch: "main"), Sample.session("b", branch: "feature", minutes: 1)]
		let provisional = SessionTree(sessions: sessions) { .folder($0.cwd!) }
		let resolved = SessionTree(sessions: sessions, project: Sample.project)
		#expect(resolved.projects.map(\.key) == [.repo("/r/App")])
		#expect(provisional.projects.map(\.id) == resolved.projects.map(\.id))
		#expect(provisional.projects.flatMap(\.branches).map(\.id) == resolved.projects.flatMap(\.branches).map(\.id))
		#expect(ProjectKey.scratch.id != ProjectKey.unknown.id)
	}

	/// A cwd still resolving joins the repository already found at the same path: one project, never two with one id.
	@Test func unresolvedFolderJoinsTheRepositoryAtItsPath() {
		let sessions = [Sample.session("root", minutes: 1), Sample.session("sub", cwd: "/r/App/Sources")]
		let tree = SessionTree(sessions: sessions) { $0.id == "root" ? .folder("/r/App") : .repo("/r/App") }
		#expect(tree.projects.map(\.key) == [.repo("/r/App")])
		#expect(tree.projects.first?.count == 2)
	}

	@Test func alphabeticalOrdersProjectsByNameWithScratchLast() {
		let sessions = [
			Sample.session("scratch", cwd: "/tmp/x", minutes: 100),
			Sample.session("web", cwd: "/r/web", minutes: 0),
			Sample.session("app-old", cwd: "/r/App", branch: "main", minutes: 50),
			Sample.session("zed", cwd: "/r/Zed", minutes: 5),
			Sample.session("app-new", cwd: "/r/App", branch: "main", minutes: 20),
			Sample.session("app-feature", cwd: "/r/App", branch: "feature", minutes: 30),
		]
		let tree = SessionTree(sessions: sessions, project: Sample.project, order: .alphabetical)
		#expect(tree.projects.map(\.key.displayName) == ["App", "web", "Zed", "Scratch"])
		#expect(tree.projects[0].branches.map(\.name) == ["main", "feature"])
		#expect(tree.projects[0].branches[0].sessions.map(\.id) == ["app-new", "app-old"])
		#expect(SessionTree(sessions: sessions, project: Sample.project).projects.map(\.key.displayName) == ["web", "Zed", "App", "Scratch"])
	}

	@Test func emptyInputGivesAnEmptyTree() {
		let tree = SessionTree(sessions: [], project: Sample.project)
		#expect(tree.isEmpty && tree.pinned.isEmpty)
	}
}
