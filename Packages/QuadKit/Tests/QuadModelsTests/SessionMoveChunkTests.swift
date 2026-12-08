import Foundation
import Testing
@testable import QuadModels

/// `SessionMoveChunk`: its wire form and how much one carries over Nearby and over iCloud.
struct SessionMoveChunkTests {
	private let id = UUID()

	/// Bytes that don't compress (a simple generator, so runs are repeatable).
	private static func noise(_ count: Int) -> Data {
		var state: UInt64 = 0x9e37_79b9_7f4a_7c15
		return Data((0..<count).map { _ in
			state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
			return UInt8(truncatingIfNeeded: state >> 33)
		})
	}

	private static func lines(_ count: Int) -> Data {
		Data((0..<count).map { #"{"type":"assistant","n":\#($0)}"# + "\n" }.joined().utf8)
	}

	@Test func roundTripsItsBytes() throws {
		let bytes = Self.lines(500)
		let chunk = SessionMoveChunk(moveID: id, offset: 100, totalSize: 100 + UInt64(bytes.count), bytes: bytes)
		#expect(chunk.payload.count < bytes.count)
		let decoded = try SessionMoveChunk.decode(chunk.encoded())
		#expect(decoded == chunk)
		#expect(try decoded.bytes() == bytes)
		let empty = SessionMoveChunk(moveID: id, offset: 7, totalSize: 7, bytes: Data())
		#expect(empty.payload.isEmpty)
		#expect(try SessionMoveChunk.decode(empty.encoded()).bytes().isEmpty)
	}

	@Test func decodingIsTolerantButChecksTheOffset() throws {
		let bare = try SessionMoveChunk.decode(Data(#"{"moveID":"\#(id.uuidString)","offset":3,"totalSize":9,"extra":1}"#.utf8))
		#expect(bare.payload.isEmpty)
		#expect(throws: (any Error).self) { try SessionMoveChunk.decode(Data(#"{"moveID":"\#(id.uuidString)","offset":10,"totalSize":9}"#.utf8)) }
		#expect(throws: (any Error).self) { try SessionMoveChunk.decode(Data(#"{"moveID":"\#(id.uuidString)","offset":3}"#.utf8)) }
		let garbage = try SessionMoveChunk.decode(Data(#"{"moveID":"\#(id.uuidString)","offset":0,"totalSize":9,"payload":"AAAA"}"#.utf8))
		#expect(throws: (any Error).self) { try garbage.bytes() }
	}

	@Test func nearbyCarries256KiB() throws {
		let bytes = Self.noise(300 << 10)
		let chunk = SessionMoveChunk.nearby(moveID: id, offset: 0, totalSize: UInt64(bytes.count), bytes: bytes)
		#expect(try chunk.bytes() == bytes.prefix(256 << 10))
		let short = SessionMoveChunk.nearby(moveID: id, offset: 0, totalSize: 5, bytes: Data("abcde".utf8))
		#expect(try short.bytes() == Data("abcde".utf8))
	}

	@Test func cloudCarries512KiBWhenItFits() throws {
		let bytes = Self.noise(600 << 10)
		let chunk = SessionMoveChunk.cloud(moveID: id, offset: 0, totalSize: UInt64(bytes.count), bytes: bytes)
		#expect(try chunk.bytes().count == 512 << 10)
		#expect(try chunk.encoded().count < SessionMoveChunk.cloudPayloadLimit)
	}

	@Test func cloudHalvesUntilThePayloadFits() throws {
		let bytes = Self.noise(600 << 10)
		let chunk = SessionMoveChunk.cloud(moveID: id, offset: 40, totalSize: 40 + UInt64(bytes.count), bytes: bytes, payloadLimit: 200_000)
		#expect(try chunk.bytes() == bytes.prefix(128 << 10))
		#expect(try chunk.encoded().count < 200_000)
		let tiny = SessionMoveChunk.cloud(moveID: id, offset: 0, totalSize: 4, bytes: Data("abcd".utf8), payloadLimit: 1)
		#expect(try tiny.bytes() == Data("a".utf8))
	}
}
