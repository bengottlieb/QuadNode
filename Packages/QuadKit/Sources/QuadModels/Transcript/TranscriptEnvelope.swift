import Foundation

/// Fields shared by the chained entries of a transcript (user, assistant, attachment, system, ...).
/// Every field is optional: metadata entries (custom-title, last-prompt, ...) carry none of the chain fields.
public struct TranscriptEnvelope: Sendable, Hashable, Decodable {
	public let uuid: String?
	/// Previous entry in the chain; nil for the first entry and right after a compact boundary.
	public let parentUuid: String?
	/// Set on `compact_boundary` system entries: the uuid the chain continued from before compaction.
	public let logicalParentUuid: String?
	public let sessionId: String?
	public let cwd: String?
	/// ISO-8601 with fractional seconds, e.g. `2026-11-30T10:00:00.030Z`. See `date`.
	public let timestamp: String?
	public let isSidechain: Bool?
	/// Injected context (command caveats, reminders); not typed by the user.
	public let isMeta: Bool?
	/// The synthetic user message that carries a compaction summary.
	public let isCompactSummary: Bool?
	public let gitBranch: String?
	public let version: String?
	public let entrypoint: String?
	/// Subagent id; present in `<session>/subagents/agent-<id>.jsonl` files.
	public let agentId: String?

	public var date: Date? { timestamp.flatMap(TranscriptEnvelope.parseDate) }

	private enum Keys: String, CodingKey {
		case uuid, parentUuid, logicalParentUuid, sessionId, cwd, timestamp, isSidechain, isMeta, isCompactSummary, gitBranch, version, entrypoint, agentId
	}

	/// Tolerant: a field with an unexpected type decodes as nil instead of throwing.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		func string(_ key: Keys) -> String? { try? container.decode(String.self, forKey: key) }
		func bool(_ key: Keys) -> Bool? { try? container.decode(Bool.self, forKey: key) }
		uuid = string(.uuid)
		parentUuid = string(.parentUuid)
		logicalParentUuid = string(.logicalParentUuid)
		sessionId = string(.sessionId)
		cwd = string(.cwd)
		timestamp = string(.timestamp)
		isSidechain = bool(.isSidechain)
		isMeta = bool(.isMeta)
		isCompactSummary = bool(.isCompactSummary)
		gitBranch = string(.gitBranch)
		version = string(.version)
		entrypoint = string(.entrypoint)
		agentId = string(.agentId)
	}

	public static func parseDate(_ string: String) -> Date? {
		if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string) { return date }
		return try? Date.ISO8601FormatStyle().parse(string)
	}
}
