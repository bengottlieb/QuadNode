import Foundation

/// `~/.claude/sessions/<pid>.json`: one file per running CLI process. A session whose id appears
/// here with a live pid is owned by that process, so we may only view it read-only.
/// (The sibling `<pid>.<hash>.key` files are secrets: never read them.)
public struct LiveSessionRecord: Sendable, Hashable, Codable {
	public let pid: Int32
	public let sessionId: String
	public let cwd: String?
	/// e.g. `busy`, `idle`.
	public let status: String?
	public let name: String?
	/// e.g. `interactive`.
	public let kind: String?
	/// e.g. `cli`, `claude-desktop`.
	public let entrypoint: String?
	/// Milliseconds since 1970.
	public let startedAt: Double?
	/// Milliseconds since 1970.
	public let updatedAt: Double?

	public var updatedDate: Date? { updatedAt.map { Date(timeIntervalSince1970: $0 / 1000) } }
}
