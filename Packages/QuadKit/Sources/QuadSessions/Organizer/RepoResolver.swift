import Foundation
import Synchronization

/// Maps a cwd to its `ProjectKey`. Implementations may block on the filesystem: call off the main actor.
public protocol ProjectResolving: Sendable {
	func project(forPath cwd: String) -> ProjectKey
}

/// Maps a session's cwd to its `ProjectKey` with filesystem reads only (no git subprocess), caching per cwd.
/// Temporary directories group as `.scratch`; otherwise the nearest ancestor with a `.git` decides, and a
/// linked worktree's `.git` file points back at its main repository so worktrees group under it.
public final class RepoResolver: ProjectResolving {
	public static let defaultScratchRoots = ["/tmp", "/private/tmp", "/var/folders", "/private/var/folders", FileManager.default.temporaryDirectory.path]

	private let scratchRoots: [String]
	/// Fixed answers for paths that don't exist on this Mac (demo mode).
	private let known: [String: ProjectKey]
	private let cache = Mutex<[String: ProjectKey]>([:])

	public init(scratchRoots: [String] = RepoResolver.defaultScratchRoots, known: [String: ProjectKey] = [:]) {
		self.scratchRoots = scratchRoots.map(Self.normalized)
		self.known = known
	}

	public func project(for session: SessionSummary) -> ProjectKey {
		session.cwd.map(project(forPath:)) ?? .unknown
	}

	public func project(forPath cwd: String) -> ProjectKey {
		if let cached = cache.withLock({ $0[cwd] }) { return cached }
		let key = resolve(Self.normalized(cwd))
		cache.withLock { $0[cwd] = key }
		return key
	}

	/// A cwd that no longer exists (or isn't a directory) falls back to a folder group by its path.
	private func resolve(_ path: String) -> ProjectKey {
		if let key = known[path] { return key }
		if scratchRoots.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) { return .scratch }
		var isDirectory: ObjCBool = false
		guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else { return .folder(path) }
		var directory = path
		while true {
			if let root = Self.repoRoot(at: URL(filePath: directory, directoryHint: .isDirectory)) { return .repo(root) }
			let parent = (directory as NSString).deletingLastPathComponent
			guard !parent.isEmpty, parent != directory else { return .folder(path) }
			directory = parent
		}
	}

	/// The repository root if `directory` has a `.git`: the directory itself for a `.git` folder (or a
	/// submodule's `.git` file), the main repository for a worktree (`gitdir: <main>/.git/worktrees/<name>`).
	static func repoRoot(at directory: URL) -> String? {
		let git = directory.appending(path: ".git")
		var isDirectory: ObjCBool = false
		guard FileManager.default.fileExists(atPath: git.path, isDirectory: &isDirectory) else { return nil }
		let here = normalized(directory.path)
		guard !isDirectory.boolValue else { return here }
		guard let contents = try? String(contentsOf: git, encoding: .utf8), let line = contents.split(whereSeparator: \.isNewline).first, line.hasPrefix("gitdir:") else { return here }
		let target = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
		let gitDir = target.hasPrefix("/") ? URL(filePath: target) : directory.appending(path: target)
		let resolved = normalized(gitDir.path)
		guard let range = resolved.range(of: "/.git/worktrees/") else { return here }
		return String(resolved[..<range.lowerBound])
	}

	/// Standardized (no `.`/`..`), without a trailing slash.
	static func normalized(_ path: String) -> String {
		var result = URL(filePath: path).standardized.path
		while result.count > 1, result.hasSuffix("/") { result.removeLast() }
		return result
	}
}
