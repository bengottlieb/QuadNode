import Foundation

/// What a session's working copy offers to review: its uncommitted changes, and the branch against the default branch
/// when it's on another branch.
public struct CodexReviewScope: Hashable, Sendable {
	/// The checked-out branch; nil when HEAD is detached.
	public var branch: String?
	public var hasUncommitted: Bool
	/// The default branch to review against (`main`, or `origin/main` without a local one); nil when there's none or it's
	/// the checked-out branch.
	public var base: String?
	/// Commits on HEAD that `base` doesn't have.
	public var commitsAhead: Int

	public init(branch: String?, hasUncommitted: Bool, base: String?, commitsAhead: Int = 0) {
		self.branch = branch
		self.hasUncommitted = hasUncommitted
		self.base = base
		self.commitsAhead = commitsAhead
	}

	/// Uncommitted changes when there are any; else the branch when it has commits of its own; else uncommitted (which
	/// then has nothing to review).
	public var defaultTarget: CodexReviewTarget {
		if !hasUncommitted, let base, commitsAhead > 0 { return .branch(base: base) }
		return .uncommitted
	}

	/// The targets to offer: always uncommitted changes, plus the branch when there's a base.
	public var targets: [CodexReviewTarget] {
		[.uncommitted] + (base.map { [.branch(base: $0)] } ?? [])
	}

	/// Nothing for Codex to look at: no uncommitted changes, and for the branch also no commits of its own (Codex's branch
	/// review diffs the working tree against the merge base, so uncommitted changes count there too).
	public func isEmpty(_ target: CodexReviewTarget) -> Bool {
		switch target {
		case .uncommitted: !hasUncommitted
		case .branch: !hasUncommitted && commitsAhead == 0
		}
	}
}

#if os(macOS)
	extension CodexReviewScope {
		/// Reads the working copy `folder` is in with `git`. `.notARepository` when git is missing, the folder isn't in a
		/// working copy, or `git status` fails. Blocks: call through `BlockingIO`.
		public static func read(at folder: String, git: URL? = nil) -> Result<CodexReviewScope, CodexReviewError> {
			guard let git = git ?? GitExecutable.located, let status = GitWorkingCopy.status(at: folder, git: git) else { return .failure(.notARepository) }
			let base = defaultBranch(in: folder, git: git).flatMap { $0 == status.branch ? nil : $0 }
			let ahead = base.flatMap { GitCommand.run(git, in: folder, ["rev-list", "--count", $0 + "..HEAD"]) }.flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
			return .success(CodexReviewScope(branch: status.branch, hasUncommitted: status.hasUncommitted, base: base, commitsAhead: ahead))
		}

		/// `origin/HEAD`'s branch (local if there is one, else the remote one), else a local `main` or `master`.
		static func defaultBranch(in folder: String, git: URL) -> String? {
			func exists(_ ref: String) -> Bool { GitCommand.run(git, in: folder, ["rev-parse", "--verify", "--quiet", ref]) != nil }
			if let remote = GitCommand.run(git, in: folder, ["symbolic-ref", "--short", "refs/remotes/origin/HEAD"])?.trimmingCharacters(in: .whitespacesAndNewlines), remote.hasPrefix("origin/") {
				let local = String(remote.dropFirst("origin/".count))
				return exists("refs/heads/" + local) ? local : remote
			}
			return ["main", "master"].first { exists("refs/heads/" + $0) }
		}
	}
#endif
