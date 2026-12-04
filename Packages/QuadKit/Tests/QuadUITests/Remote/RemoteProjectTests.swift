import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// Where another Mac's sessions go in the sidebar: the local section of the same repository, else a stable section of
/// their own; branches group as for local sessions.
@MainActor struct RemoteProjectTests {
	typealias F = RemoteFixtures

	/// A temp checkout of `github.com/owner/app` (the same repository as `RemoteFixtures.app`).
	private func checkout() throws -> URL {
		let root = FileManager.default.temporaryDirectory.appending(path: "RemoteProjectTests-\(UUID().uuidString)/App")
		try FileManager.default.createDirectory(at: root.appending(path: ".git"), withIntermediateDirectories: true)
		try "[remote \"origin\"]\n\turl = git@github.com:Owner/App.git\n".write(to: root.appending(path: ".git/config"), atomically: true, encoding: .utf8)
		return root
	}

	@Test func sameRepositoryJoinsTheLocalSectionWithItsBranches() async throws {
		let root = try checkout()
		defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
		let path = root.path(percentEncoded: false)
		let local = F.local("here", cwd: path, branch: "main", minutes: 3)
		let remote = [F.session("on-main", branch: "main", minutes: 1), F.session("on-feature", branch: "feature", minutes: 2)]
		let workspace = F.workspace(projects: RepoResolver(scratchRoots: []), local: [local], nodes: [F.node(sessions: remote)])
		let key = { workspace.project(for: local) }
		#expect(await F.eventually { key().kind == .repo && workspace.sessions.allSatisfy { workspace.project(for: $0) == key() } })
		#expect(key().displayName == "App")

		let tree = workspace.sessionTree()
		#expect(tree.projects.map(\.id) == [key().id])
		let branches = try #require(tree.projects.first).branches
		#expect(branches.map(\.name) == ["main", "feature"])
		#expect(branches.map { $0.sessions.map(\.id) } == [["node:studio:on-main", "here"], ["node:studio:on-feature"]])
		#expect(tree.projects.first?.count == 3)
	}

	@Test func unknownRepositoryGetsAStableSectionOfItsOwn() throws {
		let lib = NodeProject(identity: .remote("github.com/owner/lib"), displayName: "Lib", path: "/Users/them/Lib")
		let node = F.node(sessions: [F.session("a", project: lib.id), F.session("b", project: lib.id, minutes: 5), F.session("c", project: "scratch")], projects: [lib])
		func tree() -> SessionTree {
			F.workspace(local: [F.local("here", cwd: "/Users/me/Notes")], nodes: [node]).sessionTree()
		}
		let first = tree()
		let section = try #require(first.projects.first { $0.key.displayName == "Lib" })
		#expect(section.id == "remote-project:remote:github.com/owner/lib" && section.key.kind == .repo)
		#expect(section.branches.flatMap(\.sessions).map(\.id) == ["node:studio:a", "node:studio:b"])
		#expect(first.projects.last?.key == .scratch && first.projects.last?.branches.first?.sessions.map(\.id) == ["node:studio:c"])
		#expect(tree().projects.map(\.id) == first.projects.map(\.id))
		#expect(first.disclosureIDs.contains(section.id))
		#expect(SidebarExpansion(stored: SidebarExpansion(collapsed: [section.id]).stored).collapsed == [section.id])
	}

	@Test func noRemoteSessionsResolveNoIdentities() {
		let workspace = F.workspace(local: [F.local("here", cwd: "/Users/me/Notes")], nodes: [])
		#expect(workspace.localProjectsByIdentity.isEmpty)
	}
}
