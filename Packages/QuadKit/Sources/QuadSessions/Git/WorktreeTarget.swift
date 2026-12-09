import Foundation

/// Where a new session's worktree would go for a chosen folder: the main repository the folder belongs to (a linked
/// worktree's folder counts as its main repository, as for the CLI) and the worktree folders it already has.
public struct WorktreeTarget: Sendable, Hashable {
	/// The main repository's root.
	public let repositoryRoot: String
	/// Folder names already under `<repositoryRoot>/.claude/worktrees`.
	public let existingFolders: Set<String>

	public init(repositoryRoot: String, existingFolders: Set<String>) {
		self.repositoryRoot = repositoryRoot
		self.existingFolders = existingFolders
	}

	/// The target for `folder`; nil when it isn't inside a git repository. Reads the filesystem (no git subprocess): call
	/// through `BlockingIO`.
	public static func resolve(folder: URL) -> WorktreeTarget? {
		let key = RepoResolver(scratchRoots: []).project(forPath: folder.path(percentEncoded: false))
		guard key.kind == .repo else { return nil }
		let worktrees = WorktreeName.worktreesFolder(repositoryRoot: key.rootPath)
		let existing = (try? FileManager.default.contentsOfDirectory(atPath: worktrees.path(percentEncoded: false))) ?? []
		return WorktreeTarget(repositoryRoot: key.rootPath, existingFolders: Set(existing))
	}

	/// What's wrong with `name` here: `WorktreeName.problem(with:)`, or a worktree of that name already exists (the CLI
	/// would reuse it rather than start a fresh one).
	public func problem(with name: String) -> String? {
		if let problem = WorktreeName.problem(with: name) { return problem }
		return existingFolders.contains(WorktreeName.folderName(for: name)) ? "This project already has a worktree with that name." : nil
	}

	/// A fresh default name.
	public func suggestedName() -> String {
		WorktreeName.suggestion(avoiding: existingFolders)
	}

	/// The worktree's folder for `name`.
	public func folder(for name: String) -> URL {
		WorktreeName.folder(for: name, repositoryRoot: repositoryRoot)
	}
}
