import Foundation

/// What a checkout has checked out, from `<gitdir>/HEAD` (a linked worktree's `.git` file is followed to its own git
/// directory, which has its own HEAD). Text only: no git subprocess.
public enum GitHead: Sendable, Hashable {
	/// On a branch: its short name (`main` for `refs/heads/main`; any other ref as written).
	case branch(String)
	/// Not on a branch: the commit checked out.
	case detached(commit: String)

	/// The HEAD of the checkout at `root`; nil when it isn't one or HEAD can't be read.
	public static func read(checkoutAt root: URL) -> GitHead? {
		guard let gitDirectory = ProjectIdentityResolver.gitDirectory(of: root), let text = try? String(contentsOf: gitDirectory.appending(path: "HEAD"), encoding: .utf8) else { return nil }
		return parse(text)
	}

	/// `ref: refs/heads/<name>` is a branch, a bare object id (40 or 64 hex digits) is detached; anything else is nil.
	static func parse(_ text: String) -> GitHead? {
		let line = text.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
		if line.hasPrefix("ref:") {
			let ref = line.dropFirst("ref:".count).trimmingCharacters(in: .whitespaces)
			let name = ref.hasPrefix("refs/heads/") ? String(ref.dropFirst("refs/heads/".count)) : ref
			return name.isEmpty ? nil : .branch(name)
		}
		let isObjectID = [40, 64].contains(line.count) && line.allSatisfy(\.isHexDigit)
		return isObjectID ? .detached(commit: line.lowercased()) : nil
	}

	/// The branch's name; nil when detached.
	public var branchName: String? {
		guard case .branch(let name) = self else { return nil }
		return name
	}
}
