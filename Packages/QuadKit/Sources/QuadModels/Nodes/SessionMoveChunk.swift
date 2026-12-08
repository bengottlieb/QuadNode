import Foundation

/// Consecutive bytes of a moving session's transcript, owner → receiver (docs/protocol.md §9). Byte ranges, not
/// lines: the receiver writes them as they are, at `offset`.
public struct SessionMoveChunk: Sendable, Hashable {
	public var moveID: UUID
	/// Where the carried bytes start in the owner's file.
	public var offset: UInt64
	/// The size of the owner's snapshot: the move's bytes end there.
	public var totalSize: UInt64
	/// The raw bytes, zlib-compressed (as `TranscriptChunk`'s); empty when there are none.
	public var payload: Data

	public init(moveID: UUID, offset: UInt64, totalSize: UInt64, bytes: Data) {
		self.moveID = moveID
		self.offset = offset
		self.totalSize = totalSize
		payload = bytes.isEmpty ? Data() : (try? (bytes as NSData).compressed(using: .zlib) as Data) ?? Data()
	}

	/// The carried bytes; throws when the payload isn't zlib data.
	public func bytes() throws -> Data {
		payload.isEmpty ? Data() : try (payload as NSData).decompressed(using: .zlib) as Data
	}

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> SessionMoveChunk {
		try NodeSnapshot.decoder().decode(SessionMoveChunk.self, from: data)
	}
}

extension SessionMoveChunk: Codable {
	private enum CodingKeys: String, CodingKey {
		case moveID, offset, totalSize, payload
	}

	/// Tolerant: the move id, offset and total size are required; a missing payload reads as empty. An offset past the
	/// total size fails.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		moveID = try container.decode(UUID.self, forKey: .moveID)
		offset = try container.decode(UInt64.self, forKey: .offset)
		totalSize = try container.decode(UInt64.self, forKey: .totalSize)
		payload = (try? container.decode(Data.self, forKey: .payload)) ?? Data()
		guard offset <= totalSize else { throw DecodingError.dataCorruptedError(forKey: .offset, in: container, debugDescription: "Offset past the end") }
	}
}
