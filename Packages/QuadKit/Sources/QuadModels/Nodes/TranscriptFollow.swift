import Foundation

/// A follow marker: a node asking the node that owns a session for that session's transcript (docs/protocol.md §6).
/// The follower sends it when it opens the session, again about every 30 s as a heartbeat and whenever its cursor
/// advances (the ack), and once with `isStopped` when it leaves. The owner serves a follow for a while after its
/// timestamp, so a follower that goes away without stopping is dropped.
public struct TranscriptFollow: Sendable, Hashable {
	public var followerNodeID: String
	public var ownerNodeID: String
	/// The owner's session id (`NodeSession.id`).
	public var sessionID: String
	/// The next line index the follower needs; nil when it holds nothing of this transcript yet.
	public var cursor: Int?
	public var sentAt: Date
	/// The follower left the session: the owner stops sending.
	public var isStopped: Bool
	/// Transcript formats the follower reads besides the `claude` transcript (`codexFormat`); the owner serves a session
	/// in another format only when it's named here. Left out when empty; older followers don't send it.
	public var formats: [String]

	/// A Codex session's feed lines (`CodexTranscriptLine`).
	public static let codexFormat = "codex"
	/// What this build's followers read.
	public static let readableFormats = [codexFormat]

	public init(followerNodeID: String, ownerNodeID: String, sessionID: String, cursor: Int?, sentAt: Date = .now, isStopped: Bool = false, formats: [String] = []) {
		self.followerNodeID = followerNodeID
		self.ownerNodeID = ownerNodeID
		self.sessionID = sessionID
		self.cursor = cursor
		self.sentAt = sentAt
		self.isStopped = isStopped
		self.formats = formats
	}

	/// With `NodeSnapshot.encoder()`, like every node-to-node value.
	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> TranscriptFollow {
		try NodeSnapshot.decoder().decode(TranscriptFollow.self, from: data)
	}
}

extension TranscriptFollow: Codable {
	private enum CodingKeys: String, CodingKey {
		case followerNodeID, ownerNodeID, sessionID, cursor, sentAt, isStopped, formats
	}

	/// Tolerant: the three ids are required; a missing or negative cursor reads as nil, a missing date as now, missing
	/// or unreadable formats as none.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		followerNodeID = try container.decode(String.self, forKey: .followerNodeID)
		ownerNodeID = try container.decode(String.self, forKey: .ownerNodeID)
		sessionID = try container.decode(String.self, forKey: .sessionID)
		cursor = (try? container.decode(Int.self, forKey: .cursor)).flatMap { $0 >= 0 ? $0 : nil }
		sentAt = (try? container.decode(Date.self, forKey: .sentAt)) ?? .now
		isStopped = (try? container.decode(Bool.self, forKey: .isStopped)) ?? false
		formats = (try? container.decode([String].self, forKey: .formats)) ?? []
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(followerNodeID, forKey: .followerNodeID)
		try container.encode(ownerNodeID, forKey: .ownerNodeID)
		try container.encode(sessionID, forKey: .sessionID)
		try container.encodeIfPresent(cursor, forKey: .cursor)
		try container.encode(sentAt, forKey: .sentAt)
		try container.encode(isStopped, forKey: .isStopped)
		if !formats.isEmpty { try container.encode(formats, forKey: .formats) }
	}
}

/// The owner's answer to a follow it won't serve: the session isn't one it shares (hidden, not listed, another node's)
/// or has no transcript it can send in a format the follower reads.
public struct TranscriptUnavailable: Codable, Sendable, Hashable {
	public var ownerNodeID: String
	public var sessionID: String

	public init(ownerNodeID: String, sessionID: String) {
		self.ownerNodeID = ownerNodeID
		self.sessionID = sessionID
	}

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> TranscriptUnavailable {
		try NodeSnapshot.decoder().decode(TranscriptUnavailable.self, from: data)
	}
}
