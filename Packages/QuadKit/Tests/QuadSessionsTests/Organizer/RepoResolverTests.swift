import Foundation
import Testing
@testable import QuadSessions

struct RepoResolverTests {
	/// A temp tree; the resolver gets no scratch roots so the temp dir itself isn't scratch.
	struct Tree {
		let root: URL

		init() throws {
			root = FileManager.default.temporaryDirectory.appending(path: "RepoResolverTests-\(UUID().uuidString)")
			try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
		}

		@discardableResult
		func directory(_ path: String) throws -> String {
			let url = root.appending(path: path)
			try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
			return RepoResolver.normalized(url.path)
		}

		func file(_ path: String, _ text: String) throws {
			try Data(text.utf8).write(to: root.appending(path: path))
		}

		func remove() { try? FileManager.default.removeItem(at: root) }
	}

	@Test func gitDirectoryMakesARepoForItsSubfolders() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let repo = try tree.directory("App")
		try tree.directory("App/.git")
		let nested = try tree.directory("App/Sources/Deep")
		let resolver = RepoResolver(scratchRoots: [])
		#expect(resolver.project(forPath: repo) == .repo(repo))
		#expect(resolver.project(forPath: nested + "/") == ProjectKey(rootPath: repo, displayName: "App", kind: .repo))
	}

	@Test func worktreeGroupsUnderItsMainRepo() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let main = try tree.directory("Main")
		try tree.directory("Main/.git/worktrees/feature")
		let worktree = try tree.directory("Main/.claude/worktrees/feature")
		try tree.file("Main/.claude/worktrees/feature/.git", "gitdir: \(main)/.git/worktrees/feature\n")
		let elsewhere = try tree.directory("Elsewhere/feature2")
		try tree.file("Elsewhere/feature2/.git", "gitdir: ../../Main/.git/worktrees/feature2\n")
		let submodule = try tree.directory("Main/Vendor/Lib")
		try tree.file("Main/Vendor/Lib/.git", "gitdir: ../../.git/modules/Lib\n")
		let resolver = RepoResolver(scratchRoots: [])
		#expect(resolver.project(forPath: worktree) == .repo(main))
		#expect(resolver.project(forPath: elsewhere) == .repo(main))
		#expect(resolver.project(forPath: submodule) == .repo(submodule))
	}

	@Test func plainAndMissingFoldersGroupByPath() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let plain = try tree.directory("Notes")
		let resolver = RepoResolver(scratchRoots: [])
		let key = resolver.project(forPath: plain)
		#expect(key.kind == .folder && key.displayName == "Notes")
		let missing = plain + "/Gone/Away"
		#expect(resolver.project(forPath: missing) == .folder(missing))
	}

	@Test func temporaryDirectoriesAreScratch() {
		let resolver = RepoResolver()
		for path in ["/tmp/probe", "/private/tmp/quadnode-e2e", "/private/var/folders/xy/T/run", "/tmp"] {
			#expect(resolver.project(forPath: path) == .scratch)
		}
		#expect(resolver.project(forPath: "/tmpfoo/x").kind == .folder)
		#expect(resolver.project(for: SessionSummary(id: "x", fileURL: URL(filePath: "/dev/null"), modified: .now)) == .unknown)
	}

	@Test func resultsAreCachedPerCwd() throws {
		let tree = try Tree()
		defer { tree.remove() }
		let repo = try tree.directory("Cached")
		try tree.directory("Cached/.git")
		let resolver = RepoResolver(scratchRoots: [])
		#expect(resolver.project(forPath: repo).kind == .repo)
		try FileManager.default.removeItem(at: tree.root.appending(path: "Cached/.git"))
		#expect(resolver.project(forPath: repo).kind == .repo)
		#expect(RepoResolver(scratchRoots: []).project(forPath: repo).kind != .repo)
	}

	@Test func knownPathsOverrideTheFilesystem() {
		let resolver = RepoResolver(known: ["/Users/me/Demo/wt": .repo("/Users/me/Demo")])
		#expect(resolver.project(forPath: "/Users/me/Demo/wt/") == .repo("/Users/me/Demo"))
	}
}
