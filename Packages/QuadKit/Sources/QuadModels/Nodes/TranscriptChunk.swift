import Foundation

/// Consecutive raw lines of a session's transcript, sent by the node that owns it to a node following it
/// (docs/protocol.md §6). Line indexes count every newline-terminated line of the owner's file from 0.
public struct TranscriptChunk: Sendable, Hashable {
	public var ownerNodeID: String
	public var sessionID: String
	/// The index of the first line carried.
	public var startLine: Int
	public var lineCount: Int
	/// The first line this owner will ever send for this follow: above 0 when earlier history was skipped.
	public var firstLine: Int
	/// The raw JSONL lines joined by newlines, zlib-compressed; empty when `lineCount` is 0.
	public var payload: Data

	public init(ownerNodeID: String, sessionID: String, startLine: Int, firstLine: Int, lines: [Data]) {
		self.ownerNodeID = ownerNodeID
		self.sessionID = sessionID
		self.startLine = startLine
		self.firstLine = firstLine
		lineCount = lines.count
		let joined = Data(lines.joined(separator: [UInt8(ascii: "\n")]))
		payload = joined.isEmpty ? Data() : (try? (joined as NSData).compressed(using: .zlib) as Data) ?? Data()
	}

	/// The index after the last line carried.
	public var endLine: Int { startLine + lineCount }

	/// The carried lines, without newlines; throws when the payload doesn't hold `lineCount` of them.
	public func lines() throws -> [Data] {
		guard lineCount > 0 else { return [] }
		let joined = payload.isEmpty ? Data() : try (payload as NSData).decompressed(using: .zlib) as Data
		let lines = joined.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).map { Data($0) }
		guard lines.count == lineCount else { throw CocoaError(.coderInvalidValue) }
		return lines
	}

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> TranscriptChunk {
		try NodeSnapshot.decoder().decode(TranscriptChunk.self, from: data)
	}
}

extension TranscriptChunk: Codable {
	private enum CodingKeys: String, CodingKey {
		case ownerNodeID, sessionID, startLine, lineCount, firstLine, payload
	}

	/// Tolerant: the ids and `startLine` are required; missing counts read as 0 and a missing payload as empty. Negative
	/// line numbers fail.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		ownerNodeID = try container.decode(String.self, forKey: .ownerNodeID)
		sessionID = try container.decode(String.self, forKey: .sessionID)
		startLine = try container.decode(Int.self, forKey: .startLine)
		lineCount = (try? container.decode(Int.self, forKey: .lineCount)) ?? 0
		firstLine = (try? container.decode(Int.self, forKey: .firstLine)) ?? 0
		payload = (try? container.decode(Data.self, forKey: .payload)) ?? Data()
		guard startLine >= 0, lineCount >= 0, firstLine >= 0 else { throw DecodingError.dataCorruptedError(forKey: .startLine, in: container, debugDescription: "Negative line number") }
	}
}
