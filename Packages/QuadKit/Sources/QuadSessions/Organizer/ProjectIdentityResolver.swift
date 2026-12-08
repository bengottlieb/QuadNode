import Foundation
import QuadModels
import Synchronization

/// Maps a `ProjectKey` to its `ProjectIdentity`, the same for the repository on every Mac: a repository by its normalized
/// git remote (read from `<root>/.git/config`, no git subprocess), a folder or a repository without a usable remote by its
/// folder name, scratch as scratch. Caches per root; may block on the filesystem, so call off the main actor.
public final class ProjectIdentityResolver: Sendable {
	private let cache = Mutex<[String: ProjectIdentity]>([:])

	public init() {}

	public func identity(for key: ProjectKey) -> ProjectIdentity {
		switch key.kind {
		case .scratch: return .scratch
		case .folder: return .folder(key.displayName)
		case .repo:
			if let cached = cache.withLock({ $0[key.rootPath] }) { return cached }
			let identity = Self.remote(ofRepoAt: key.rootPath).map(ProjectIdentity.remote) ?? .folder(key.displayName)
			cache.withLock { $0[key.rootPath] = identity }
			return identity
		}
	}

	/// The normalized remote from the repository's config. `RepoResolver` already maps a linked worktree to its main
	/// repository; a submodule's `.git` file points at its own git directory, which holds its config.
	static func remote(ofRepoAt root: String) -> String? {
		guard let gitDirectory = gitDirectory(of: URL(filePath: root, directoryHint: .isDirectory)), let text = try? String(contentsOf: gitDirectory.appending(path: "config"), encoding: .utf8) else { return nil }
		return GitRemote.remote(inConfig: text)
	}

	/// `<root>/.git` when it's a folder, else the `gitdir:` its `.git` file names (a linked worktree's or a submodule's own
	/// git directory). Shared with `GitHead`.
	static func gitDirectory(of root: URL) -> URL? {
		let git = root.appending(path: ".git")
		var isDirectory: ObjCBool = false
		guard FileManager.default.fileExists(atPath: git.path, isDirectory: &isDirectory) else { return nil }
		guard !isDirectory.boolValue else { return git }
		guard let contents = try? String(contentsOf: git, encoding: .utf8), let line = contents.split(whereSeparator: \.isNewline).first, line.hasPrefix("gitdir:") else { return nil }
		let target = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
		return target.hasPrefix("/") ? URL(filePath: target) : root.appending(path: target)
	}
}
