import Foundation
import QuadModels

/// `git status --porcelain=v2 --branch` output, parsed. Any entry line (changed, renamed, unmerged or untracked)
/// means uncommitted changes; `# branch.ab +N -M` gives the commits ahead of and behind the upstream.
public struct GitStatus: Sendable, Hashable {
	/// HEAD's commit; nil before the first commit (`(initial)`).
	public var commit: String?
	/// The checked-out branch; nil when HEAD is detached.
	public var branch: String?
	/// The upstream (`origin/main`); nil when the branch has none.
	public var upstream: String?
	public var ahead = 0
	public var behind = 0
	public var hasUncommitted = false
	/// How many entries (changed, renamed, unmerged or untracked paths) it listed.
	public var changeCount = 0

	/// Nil unless the output has the `# branch.oid` header `--branch` always writes (garbage, or another command's output).
	public init?(porcelain: String) {
		var sawHeader = false
		for line in porcelain.split(whereSeparator: \.isNewline) {
			if line.hasPrefix("# ") {
				sawHeader = absorbHeader(line.dropFirst(2)) || sawHeader
			} else if let kind = line.first, "12u?".contains(kind), line.dropFirst().first == " " {
				hasUncommitted = true
				changeCount += 1
			}
		}
		guard sawHeader else { return nil }
	}

	/// Commits not on any remote need counting separately (`git rev-list --count HEAD --not --remotes`): there's a
	/// commit, but no upstream to be ahead of.
	public var needsUnpublishedCount: Bool { commit != nil && upstream == nil }

	/// The pending state, with `unpublished` (the commits on no remote branch) standing in for `ahead` without an upstream.
	public func pendingChanges(unpublished: Int = 0) -> PendingChanges {
		PendingChanges(hasUncommitted: hasUncommitted, unpushedCount: upstream == nil ? unpublished : ahead)
	}

	/// Returns true for the `branch.oid` header.
	private mutating func absorbHeader(_ header: Substring) -> Bool {
		let parts = header.split(separator: " ", maxSplits: 1).map(String.init)
		guard parts.count == 2 else { return false }
		let value = parts[1]
		switch parts[0] {
		case "branch.oid":
			commit = value == "(initial)" ? nil : value
			return true
		case "branch.head": branch = value == "(detached)" ? nil : value
		case "branch.upstream": upstream = value
		case "branch.ab":
			let counts = value.split(separator: " ").map { Int($0.dropFirst()) ?? 0 }
			ahead = max(0, counts.first ?? 0)
			behind = max(0, counts.dropFirst().first ?? 0)
		default: break
		}
		return false
	}
}
