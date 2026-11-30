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

	@Test func emptyInputGivesAnEmptyTree() {
		let tree = SessionTree(sessions: [], project: Sample.project)
		#expect(tree.isEmpty && tree.pinned.isEmpty)
	}
}
