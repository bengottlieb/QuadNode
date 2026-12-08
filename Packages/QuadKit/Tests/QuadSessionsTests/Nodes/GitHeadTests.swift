import Foundation
import Testing
@testable import QuadSessions

struct GitHeadTests {
	typealias Tree = RepoResolverTests.Tree
	static let commit = "3f2a1c9e8b7d6a5f4e3d2c1b0a9f8e7d6c5b4a39"

	@Test func parsesBranchesAndDetachedHeads() {
		#expect(GitHead.parse("ref: refs/heads/main\n") == .branch("main"))
		#expect(GitHead.parse("ref:refs/heads/feature/move-session") == .branch("feature/move-session"))
		#expect(GitHead.parse("ref: refs/remotes/origin/main\n") == .branch("refs/remotes/origin/main"))
		#expect(GitHead.parse(Self.commit.uppercased() + "\n") == .detached(commit: Self.commit))
		#expect(GitHead.parse(String(repeating: "a", count: 64)) == .detached(commit: String(repeating: "a", count: 64)))
		#expect(GitHead.parse("ref: \n") == nil)
		#expect(GitHead.parse("") == nil)
		#expect(GitHead.parse("not a head") == nil)
		#expect(GitHead.parse(String(Self.commit.dropLast())) == nil)
		#expect(GitHead.branch("main").branchName == "main")
		#expect(GitHead.detached(commit: Self.commit).branchName == nil)
	}

	@Test func readsACheckoutsHead() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let repo = try tree.directory("App")
		try tree.directory("App/.git")
		try tree.file("App/.git/HEAD", "ref: refs/heads/develop\n")
		#expect(GitHead.read(checkoutAt: URL(filePath: repo)) == .branch("develop"))
		let plain = try tree.directory("Plain")
		#expect(GitHead.read(checkoutAt: URL(filePath: plain)) == nil)
	}

	@Test func followsAWorktreesGitFileToItsOwnHead() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let main = try tree.directory("Main")
		try tree.directory("Main/.git/worktrees/feature")
		try tree.file("Main/.git/HEAD", "ref: refs/heads/main\n")
		try tree.file("Main/.git/worktrees/feature/HEAD", Self.commit + "\n")
		let worktree = try tree.directory("Elsewhere/feature")
		try tree.file("Elsewhere/feature/.git", "gitdir: \(main)/.git/worktrees/feature\n")
		#expect(GitHead.read(checkoutAt: URL(filePath: worktree)) == .detached(commit: Self.commit))
		try tree.directory("Elsewhere/relative")
		try tree.file("Elsewhere/relative/.git", "gitdir: ../../Main/.git/worktrees/feature\n")
		try tree.file("Main/.git/worktrees/feature/HEAD", "ref: refs/heads/feature\n")
		#expect(GitHead.read(checkoutAt: tree.root.appending(path: "Elsewhere/relative")) == .branch("feature"))
	}
}
