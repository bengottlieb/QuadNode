import Foundation

/// The owner's small signal to a node following a session through iCloud (docs/protocol.md §8): something new for that
/// follower is waiting in the transfer zone. The owner rewrites it whenever it writes a chunk or a live state there; the
/// follower fetches the transfer zone when it changes.
public struct TranscriptFeedHead: Sendable, Hashable {
	public var ownerNodeID: String
	public var followerNodeID: String
	/// The owner's session id (`NodeSession.id`).
	public var sessionID: String
	/// The line after the last line written for this follower; nil before the first chunk.
	public var endLine: Int?
	public var updatedAt: Date

	public init(ownerNodeID: String, followerNodeID: String, sessionID: String, endLine: Int?, updatedAt: Date = .now) {
		self.ownerNodeID = ownerNodeID
		self.followerNodeID = followerNodeID
		self.sessionID = sessionID
		self.endLine = endLine
		self.updatedAt = updatedAt
	}

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> TranscriptFeedHead {
		try NodeSnapshot.decoder().decode(TranscriptFeedHead.self, from: data)
	}
}

extension TranscriptFeedHead: Codable {
	private enum CodingKeys: String, CodingKey {
		case ownerNodeID, followerNodeID, sessionID, endLine, updatedAt
	}

	/// Tolerant: the three ids are required; a missing or negative line reads as nil, a missing date as the distant past.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		ownerNodeID = try container.decode(String.self, forKey: .ownerNodeID)
		followerNodeID = try container.decode(String.self, forKey: .followerNodeID)
		sessionID = try container.decode(String.self, forKey: .sessionID)
		endLine = (try? container.decode(Int.self, forKey: .endLine)).flatMap { $0 >= 0 ? $0 : nil }
		updatedAt = (try? container.decode(Date.self, forKey: .updatedAt)) ?? .distantPast
	}
}
