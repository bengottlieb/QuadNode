import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// `CodexReviewScope.read` against real repositories in a temp folder; skipped when no git is installed.
@Suite(.enabled(if: GitExecutable.located != nil)) struct CodexReviewScopeTests {
	let folder = FileManager.default.temporaryDirectory.appending(path: "CodexReviewScopeTests-\(UUID().uuidString)")
	var repo: String { RepoResolver.normalized(folder.appending(path: "repo").path) }

	@discardableResult func git(_ arguments: String...) throws -> String {
		let git = try #require(GitExecutable.located)
		let isolated = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null", "-c", "init.defaultBranch=main"]
		return try #require(GitCommand.run(git, in: repo, isolated + arguments), "git \(arguments.joined(separator: " "))")
	}

	func write(_ name: String, _ text: String = "x") throws {
		try text.write(toFile: repo + "/" + name, atomically: true, encoding: .utf8)
	}

	func scope() throws -> CodexReviewScope { try CodexReviewScope.read(at: repo).get() }

	@Test func readsChangesBranchAndBase() throws {
		try FileManager.default.createDirectory(atPath: repo, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: folder) }
		try git("init")
		try write("README.md")
		try git("add", ".")
		try git("commit", "-m", "first")
		// On the default branch there's no branch review.
		#expect(try scope() == CodexReviewScope(branch: "main", hasUncommitted: false, base: nil))
		try write("README.md", "changed")
		#expect(try scope().hasUncommitted)
		#expect(try scope().defaultTarget == .uncommitted)

		try git("switch", "-c", "feature")
		try git("commit", "-am", "second")
		#expect(try scope() == CodexReviewScope(branch: "feature", hasUncommitted: false, base: "main", commitsAhead: 1))
		#expect(try scope().defaultTarget == .branch(base: "main"))
	}

	@Test func aFolderOutsideAWorkingCopyIsNotARepository() throws {
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: folder) }
		#expect(CodexReviewScope.read(at: folder.path) == .failure(.notARepository))
	}
}

/// A real review of a deliberate bug; spends Codex tokens.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["QUADNODE_LIVE_TESTS"] == "1", "set QUADNODE_LIVE_TESTS=1 to run live tests"), .enabled(if: CodexExecutable.locate() != nil && GitExecutable.located != nil), .timeLimit(.minutes(10)))
struct LiveCodexReviewTests {
	@Test func reviewsUncommittedChanges() async throws {
		let folder = FileManager.default.temporaryDirectory.appending(path: "LiveCodexReview-\(UUID().uuidString)")
		let repo = RepoResolver.normalized(folder.path)
		try FileManager.default.createDirectory(atPath: repo, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: folder) }
		let git = try #require(GitExecutable.located)
		let isolated = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "init.defaultBranch=main"]
		try #require(GitCommand.run(git, in: repo, isolated + ["init"]) != nil)
		try "def average(xs):\n    return sum(xs) / len(xs)\n".write(toFile: repo + "/stats.py", atomically: true, encoding: .utf8)
		try #require(GitCommand.run(git, in: repo, isolated + ["add", "."]) != nil)
		try #require(GitCommand.run(git, in: repo, isolated + ["commit", "-m", "first"]) != nil)
		try "def average(xs):\n    return sum(xs) / (len(xs) - 1)\n".write(toFile: repo + "/stats.py", atomically: true, encoding: .utf8)

		let review = try await CodexReviewRunner.run(CodexReviewRequest(target: .uncommitted), in: repo)
		#expect(!review.isEmpty)
		// Read-only: the working copy is untouched.
		#expect(try String(contentsOfFile: repo + "/stats.py", encoding: .utf8).contains("len(xs) - 1"))
	}
}
