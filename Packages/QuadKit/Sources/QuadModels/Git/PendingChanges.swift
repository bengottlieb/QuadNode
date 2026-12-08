import Foundation

/// What a git working copy has that isn't on a remote yet: uncommitted changes (staged, unstaged, untracked or
/// conflicted files), and commits not pushed (ahead of its upstream or, without one, on no remote branch).
/// Also a project's roll-up over its working copies (`merged(_:)`), as `NodeProject.pendingChanges` publishes it.
public struct PendingChanges: Sendable, Hashable {
	public var hasUncommitted: Bool
	public var unpushedCount: Int

	public init(hasUncommitted: Bool = false, unpushedCount: Int = 0) {
		self.hasUncommitted = hasUncommitted
		self.unpushedCount = unpushedCount
	}

	/// Uncommitted changes or unpushed commits.
	public var isPending: Bool { hasUncommitted || unpushedCount > 0 }

	/// Several working copies as one: uncommitted if any is, their unpushed commits summed. Nil when none is known.
	public static func merged(_ changes: some Sequence<PendingChanges?>) -> PendingChanges? {
		changes.reduce(nil) { total, next in
			guard let next else { return total }
			guard let total else { return next }
			return PendingChanges(hasUncommitted: total.hasUncommitted || next.hasUncommitted, unpushedCount: total.unpushedCount + next.unpushedCount)
		}
	}
}

extension PendingChanges: Codable {
	private enum CodingKeys: String, CodingKey {
		case uncommitted, unpushed
	}

	/// Tolerant: a missing or unreadable field reads as nothing pending.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		hasUncommitted = (try? container.decode(Bool.self, forKey: .uncommitted)) ?? false
		unpushedCount = max(0, (try? container.decode(Int.self, forKey: .unpushed)) ?? 0)
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(hasUncommitted, forKey: .uncommitted)
		try container.encode(unpushedCount, forKey: .unpushed)
	}
}
