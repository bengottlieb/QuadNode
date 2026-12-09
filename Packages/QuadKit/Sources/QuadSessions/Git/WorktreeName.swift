import Foundation

/// A worktree name for the claude CLI's `--worktree <name>`, which creates `<main repository>/.claude/worktrees/<folder>`
/// on branch `worktree-<folder>`, where the folder is the name with each `/` turned into `+`. The CLI accepts
/// `/`-separated segments of ASCII letters, digits, `.`, `_` and `-`; on top of that a name must make a valid git branch.
public enum WorktreeName {
	/// What's wrong with `name` as a worktree (and branch) name; nil when it's fine.
	public static func problem(with name: String) -> String? {
		if name.isEmpty { return "Enter a name." }
		let segments = name.split(separator: "/", omittingEmptySubsequences: false)
		if segments.contains(where: \.isEmpty) { return "A name can’t start or end with “/” or contain “//”." }
		if !name.unicodeScalars.allSatisfy({ allowed.contains($0) || $0 == "/" }) { return "Use only letters, digits, “.”, “_”, “-” and “/”." }
		if name.contains("..") { return "A name can’t contain “..”." }
		if segments.contains(where: { $0.hasPrefix(".") || $0.hasSuffix(".") || $0.hasSuffix(".lock") }) {
			return "A part of the name can’t start or end with “.” or end with “.lock”."
		}
		return nil
	}

	/// The worktree's folder name under `.claude/worktrees`.
	public static func folderName(for name: String) -> String {
		name.replacingOccurrences(of: "/", with: "+")
	}

	/// The branch the CLI checks the worktree out on.
	public static func branch(for name: String) -> String {
		"worktree-" + folderName(for: name)
	}

	/// The worktree's folder for the main repository at `repositoryRoot`.
	public static func folder(for name: String, repositoryRoot: String) -> URL {
		worktreesFolder(repositoryRoot: repositoryRoot).appending(path: folderName(for: name), directoryHint: .isDirectory)
	}

	/// `<main repository>/.claude/worktrees`, where the CLI puts every worktree of that repository.
	public static func worktreesFolder(repositoryRoot: String) -> URL {
		URL(filePath: repositoryRoot, directoryHint: .isDirectory).appending(path: ".claude/worktrees", directoryHint: .isDirectory)
	}

	private static let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")
}
