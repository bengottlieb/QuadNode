import Foundation
import Testing
@testable import QuadSessions

struct WorktreeNameTests {
	@Test(arguments: ["brisk-otter", "fix_42", "v1.2", "feature/login", "a/b/c", "-dash"])
	func validNames(_ name: String) {
		#expect(WorktreeName.problem(with: name) == nil)
	}

	@Test(arguments: ["", "has space", "/lead", "trail/", "a//b", "a..b", ".hidden", "a/.b", "end.", "x.lock", "a/b.lock/c", "ümlaut", "semi;colon", "tilde~1", "q?", "star*", "at@{"])
	func invalidNames(_ name: String) {
		#expect(WorktreeName.problem(with: name) != nil)
	}

	@Test func folderAndBranchFollowTheCLI() {
		#expect(WorktreeName.folderName(for: "feature/login") == "feature+login")
		#expect(WorktreeName.branch(for: "feature/login") == "worktree-feature+login")
		#expect(WorktreeName.branch(for: "brisk-otter") == "worktree-brisk-otter")
		#expect(WorktreeName.folder(for: "a/b", repositoryRoot: "/Users/me/App").path(percentEncoded: false) == "/Users/me/App/.claude/worktrees/a+b/")
	}

	@Test func suggestionsAreValidAndAvoidTakenNames() {
		var generator = SystemRandomNumberGenerator()
		for _ in 0..<50 {
			let name = WorktreeName.suggestion(avoiding: [], using: &generator)
			#expect(WorktreeName.problem(with: name) == nil)
		}
		let everything = Set(WorktreeName.adjectives.flatMap { adjective in WorktreeName.nouns.map { "\(adjective)-\($0)" } })
		let fallback = WorktreeName.suggestion(avoiding: everything, using: &generator)
		#expect(fallback.hasSuffix("-2") && !everything.contains(fallback))
	}

	@Test func targetResolvesTheMainRepositoryAndItsWorktrees() throws {
		let root = FileManager.default.temporaryDirectory.appending(path: "WorktreeNameTests-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: root) }
		let main = root.appending(path: "App")
		try FileManager.default.createDirectory(at: main.appending(path: ".git/worktrees/brisk-otter"), withIntermediateDirectories: true)
		let worktree = main.appending(path: ".claude/worktrees/brisk-otter")
		try FileManager.default.createDirectory(at: worktree.appending(path: "Sources"), withIntermediateDirectories: true)
		try Data("gitdir: \(main.path(percentEncoded: false))/.git/worktrees/brisk-otter\n".utf8).write(to: worktree.appending(path: ".git"))
		let fromWorktree = try #require(WorktreeTarget.resolve(folder: worktree.appending(path: "Sources")))
		#expect(fromWorktree.repositoryRoot == RepoResolver.normalized(main.path(percentEncoded: false)))
		#expect(fromWorktree.existingFolders == ["brisk-otter"])
		#expect(fromWorktree.problem(with: "brisk-otter") != nil)
		#expect(fromWorktree.problem(with: "calm-heron") == nil)
		#expect(!fromWorktree.existingFolders.contains(fromWorktree.suggestedName()))
		let plain = root.appending(path: "Notes")
		try FileManager.default.createDirectory(at: plain, withIntermediateDirectories: true)
		#expect(WorktreeTarget.resolve(folder: plain) == nil)
	}
}
