import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// `GitWorkingCopy` against real repositories in a temp folder; skipped when no git is installed.
@Suite(.enabled(if: GitExecutable.located != nil)) struct GitWorkingCopyTests {
	let folder = FileManager.default.temporaryDirectory.appending(path: "GitWorkingCopyTests-\(UUID().uuidString)")
	var repo: String { RepoResolver.normalized(folder.appending(path: "repo").path) }

	/// Runs git in `directory` without the user's signing or hooks.
	@discardableResult func git(_ arguments: String..., in directory: String? = nil) throws -> String {
		let git = try #require(GitExecutable.located)
		let isolated = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null", "-c", "init.defaultBranch=main"]
		return try #require(GitCommand.run(git, in: directory ?? repo, isolated + arguments), "git \(arguments.joined(separator: " "))")
	}

	func write(_ name: String, _ text: String = "x") throws {
		try text.write(toFile: repo + "/" + name, atomically: true, encoding: .utf8)
	}

	func changes() -> PendingChanges? { GitWorkingCopy.pendingChanges(at: repo) }

	@Test func followsCommitsPushesAndRemotes() throws {
		try FileManager.default.createDirectory(atPath: repo + "/Sources", withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: folder) }
		try git("init")
		#expect(changes() == PendingChanges())
		try write("README.md")
		#expect(changes() == PendingChanges(hasUncommitted: true))
		try git("add", ".")
		try git("commit", "-m", "first")
		// No remotes: nowhere to push, so local commits don't count.
		#expect(changes() == PendingChanges())
		try write("README.md", "changed")
		#expect(changes() == PendingChanges(hasUncommitted: true))
		try git("commit", "-am", "second")

		let remote = folder.appending(path: "remote.git").path
		try git("init", "--bare", remote, in: folder.path)
		try git("remote", "add", "origin", remote)
		// A remote but no upstream: both commits are on no remote branch.
		#expect(changes() == PendingChanges(unpushedCount: 2))
		try git("push", "-u", "origin", "main")
		#expect(changes() == PendingChanges())
		try write("Sources/New.swift")
		try git("add", ".")
		try git("commit", "-m", "third")
		#expect(changes() == PendingChanges(unpushedCount: 1))

		// A fresh branch without new commits isn't pending; one commit on it is.
		try git("push")
		try git("switch", "-c", "feature")
		#expect(changes() == PendingChanges())
		try write("Feature.swift")
		try git("add", ".")
		try git("commit", "-m", "feature")
		#expect(changes() == PendingChanges(unpushedCount: 1))
	}

	@Test func worktreesAreTheirOwnWorkingCopies() throws {
		try FileManager.default.createDirectory(atPath: repo + "/Sources/Deep", withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: folder) }
		try git("init")
		try write("README.md")
		try git("add", ".")
		try git("commit", "-m", "first")
		let worktree = RepoResolver.normalized(folder.appending(path: "wt").path)
		try git("worktree", "add", worktree, "-b", "wt")
		try FileManager.default.createDirectory(atPath: worktree + "/Sub", withIntermediateDirectories: true)
		try "x".write(toFile: worktree + "/Sub/File.swift", atomically: true, encoding: .utf8)
		#expect(GitWorkingCopy.root(containing: repo + "/Sources/Deep") == repo)
		#expect(GitWorkingCopy.root(containing: worktree + "/Sub") == worktree)
		#expect(GitWorkingCopy.pendingChanges(at: worktree) == PendingChanges(hasUncommitted: true))
	}

	@Test func notARepositoryIsUnknown() throws {
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: folder) }
		#expect(GitWorkingCopy.pendingChanges(at: folder.path) == nil)
		#expect(GitWorkingCopy.pendingChanges(at: folder.path + "/missing") == nil)
	}
}
