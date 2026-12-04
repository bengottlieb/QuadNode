import Foundation
import QuadModels
import Testing
@testable import QuadSessions

struct ProjectIdentityResolverTests {
	typealias Tree = RepoResolverTests.Tree

	@Test func repositoryIsIdentifiedByItsRemote() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let repo = try tree.directory("App")
		try tree.directory("App/.git")
		try tree.file("App/.git/config", "[remote \"origin\"]\n\turl = git@github.com:Owner/App.git\n")
		#expect(ProjectIdentityResolver().identity(for: .repo(repo)) == .remote("github.com/owner/app"))
	}

	@Test func worktreeUsesItsMainRepositorysConfig() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let main = try tree.directory("Main")
		try tree.directory("Main/.git/worktrees/feature")
		try tree.file("Main/.git/config", "[remote \"origin\"]\n\turl = https://github.com/owner/main\n")
		try tree.file("Main/.git/worktrees/feature/config", "[remote \"origin\"]\n\turl = https://github.com/wrong/one\n")
		let worktree = try tree.directory("Elsewhere/feature")
		try tree.file("Elsewhere/feature/.git", "gitdir: \(main)/.git/worktrees/feature\n")
		let key = RepoResolver(scratchRoots: []).project(forPath: worktree)
		#expect(ProjectIdentityResolver().identity(for: key) == .remote("github.com/owner/main"))
	}

	@Test func noRemoteFolderAndScratchFallBackToNames() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let bare = try tree.directory("Local Only")
		try tree.directory("Local Only/.git")
		try tree.file("Local Only/.git/config", "[core]\n\tbare = false\n")
		let noConfig = try tree.directory("NoConfig")
		try tree.directory("NoConfig/.git")
		let resolver = ProjectIdentityResolver()
		#expect(resolver.identity(for: .repo(bare)) == .folder("Local Only"))
		#expect(resolver.identity(for: .repo(noConfig)) == .folder("NoConfig"))
		#expect(resolver.identity(for: .folder("/Users/me/Notes")) == .folder("Notes"))
		#expect(resolver.identity(for: .scratch) == .scratch)
	}

	@Test func cachesPerRoot() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let repo = try tree.directory("App")
		try tree.directory("App/.git")
		try tree.file("App/.git/config", "[remote \"origin\"]\n\turl = https://github.com/owner/app\n")
		let resolver = ProjectIdentityResolver()
		#expect(resolver.identity(for: .repo(repo)) == .remote("github.com/owner/app"))
		try tree.file("App/.git/config", "[remote \"origin\"]\n\turl = https://github.com/owner/renamed\n")
		#expect(resolver.identity(for: .repo(repo)) == .remote("github.com/owner/app"))
	}
}
