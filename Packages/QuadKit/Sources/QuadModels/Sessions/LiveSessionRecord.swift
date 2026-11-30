import Foundation

/// `~/.claude/sessions/<pid>.json`: one file per running CLI process. A session whose id appears
/// here with a live pid is owned by that process, so we may only view it read-only.
/// (The sibling `<pid>.<hash>.key` files are secrets: never read them.) docs/protocol.md, "Session status signals".
public struct LiveSessionRecord: Sendable, Hashable, Codable {
	public let pid: Int32
	public let sessionId: String
	public let cwd: String?
	/// `busy`, `idle`, `waiting` (see `waitingFor`) or `shell` (terminal CLI: idle with a background shell running).
	public let status: String?
	/// Why a `waiting` process waits: `permission prompt`, `input needed`, `dialog open`, `sandbox request`, ...
	public let waitingFor: String?
	public let name: String?
	/// e.g. `interactive`; anything else is a background job.
	public let kind: String?
	/// e.g. `cli`, `claude-desktop`, `sdk-cli`, `claude-vscode`.
	public let entrypoint: String?
	/// CLI version, e.g. `2.1.330`.
	public let version: String?
	/// Set while the session is linked to Remote Control.
	public let bridgeSessionId: String?
	/// The desktop app's own id for the session.
	public let hostSessionId: String?
	/// Milliseconds since 1970.
	public let startedAt: Double?
	/// Milliseconds since 1970: any change to the record.
	public let updatedAt: Double?
	/// Milliseconds since 1970: the last change of `status`.
	public let statusUpdatedAt: Double?

	private enum CodingKeys: String, CodingKey {
		case pid, sessionId, cwd, status, waitingFor, name, kind, entrypoint, version, bridgeSessionId, hostSessionId, startedAt, updatedAt, statusUpdatedAt
	}

	/// Tolerant: only `pid` and `sessionId` are required; a field with an unexpected type decodes as nil.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		func string(_ key: CodingKeys) -> String? { try? container.decode(String.self, forKey: key) }
		func number(_ key: CodingKeys) -> Double? { try? container.decode(Double.self, forKey: key) }
		pid = try container.decode(Int32.self, forKey: .pid)
		sessionId = try container.decode(String.self, forKey: .sessionId)
		cwd = string(.cwd)
		status = string(.status)
		waitingFor = string(.waitingFor)
		name = string(.name)
		kind = string(.kind)
		entrypoint = string(.entrypoint)
		version = string(.version)
		bridgeSessionId = string(.bridgeSessionId)
		hostSessionId = string(.hostSessionId)
		startedAt = number(.startedAt)
		updatedAt = number(.updatedAt)
		statusUpdatedAt = number(.statusUpdatedAt)
	}

	public var updatedDate: Date? { updatedAt.map { Date(timeIntervalSince1970: $0 / 1000) } }
	public var startedDate: Date? { startedAt.map { Date(timeIntervalSince1970: $0 / 1000) } }
	public var statusDate: Date? { (statusUpdatedAt ?? updatedAt).map { Date(timeIntervalSince1970: $0 / 1000) } }
	public var isRemoteControlled: Bool { bridgeSessionId?.isEmpty == false }
}
