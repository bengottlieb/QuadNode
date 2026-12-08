import Foundation
import QuadModels

/// One git working copy (a main checkout or a linked worktree): where it is, and what it hasn't committed or pushed.
public enum GitWorkingCopy {
	/// The working copy `path` is in: the nearest ancestor (or `path` itself) with a `.git` folder or file. Unlike
	/// `RepoResolver`, a linked worktree is its own working copy. Reads the filesystem: call off the main actor.
	public static func root(containing path: String) -> String? {
		var directory = RepoResolver.normalized(path)
		while true {
			if FileManager.default.fileExists(atPath: directory + "/.git") { return directory }
			let parent = (directory as NSString).deletingLastPathComponent
			guard !parent.isEmpty, parent != directory else { return nil }
			directory = parent
		}
	}
}

#if os(macOS)
	extension GitWorkingCopy {
		/// The working copy's pending changes from `git status`, plus, when the branch has no upstream, its commits on no
		/// remote branch (none counted in a repository without remotes: it has nowhere to push). `git` defaults to
		/// `GitExecutable.located`. Nil if git is missing, `root` isn't a working copy, or git fails or times out.
		/// Blocks: call through `BlockingIO`.
		public static func pendingChanges(at root: String, git: URL? = nil) -> PendingChanges? {
			guard let status = status(at: root, git: git) else { return nil }
			guard status.needsUnpublishedCount else { return status.pendingChanges() }
			guard let git = git ?? GitExecutable.located else { return nil }
			guard let remotes = GitCommand.run(git, in: root, ["remote"]) else { return nil }
			guard !remotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return status.pendingChanges() }
			guard let count = GitCommand.run(git, in: root, ["rev-list", "--count", "HEAD", "--not", "--remotes"]).flatMap({ Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }) else { return nil }
			return status.pendingChanges(unpublished: count)
		}

		/// One `git status --porcelain=v2 --branch` of the working copy (its branch and uncommitted changes); nil if git is
		/// missing, `root` isn't a working copy, or git fails or times out. Blocks: call through `BlockingIO`.
		public static func status(at root: String, git: URL? = nil) -> GitStatus? {
			guard let git = git ?? GitExecutable.located, let output = GitCommand.run(git, in: root, ["status", "--porcelain=v2", "--branch"]) else { return nil }
			return GitStatus(porcelain: output)
		}
	}
#endif
