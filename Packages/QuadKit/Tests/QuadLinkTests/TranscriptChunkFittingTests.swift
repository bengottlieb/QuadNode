import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// Transcript lines cut into chunks that each fit one Nearby frame.
struct TranscriptChunkFittingTests {
	/// A JSON line carrying `bytes` of random (incompressible) base64.
	private func randomLine(_ bytes: Int) -> Data {
		let words = (0..<(bytes * 3 / 32)).map { _ in UInt64.random(in: .min ... .max) }
		let random = words.withUnsafeBytes { Data($0) }
		return Data(#"{"type":"user","uuid":"u","data":"\#(random.base64EncodedString())"}"#.utf8)
	}

	private func wireSize(_ chunk: TranscriptChunk) throws -> Int {
		try Data(nearbyMessage: TranscriptChunkMessage(chunk: chunk.encoded())).count
	}

	@Test func chunksFitTheFrameAndCoverEveryLineInOrder() throws {
		let lines = (0..<12).map { _ in randomLine(200_000) }
		let chunks = TranscriptChunk.forNearby(owner: "o", session: "s", startLine: 10, firstLine: 3, lines: lines)
		#expect(chunks.count > 1)
		for chunk in chunks {
			#expect(try wireSize(chunk) <= NodeSnapshotMessage.wireByteBudget)
			#expect(chunk.firstLine == 3)
		}
		#expect(chunks.map(\.startLine) == chunks.indices.map { index in 10 + chunks[..<index].reduce(0) { $0 + $1.lineCount } })
		#expect(try chunks.flatMap { try $0.lines() } == lines)
	}

	@Test func oversizedLineIsShrunkToFit() throws {
		let small = Data(#"{"type":"custom-title","customTitle":"x"}"#.utf8)
		let chunks = TranscriptChunk.forNearby(owner: "o", session: "s", startLine: 0, firstLine: 0, lines: [small, randomLine(2_500_000)])
		let lines = try chunks.flatMap { try $0.lines() }
		#expect(lines.count == 2)
		#expect(lines[0] == small)
		#expect(lines[1].count <= TranscriptChunk.lineByteBudget)
		for chunk in chunks { #expect(try wireSize(chunk) <= NodeSnapshotMessage.wireByteBudget) }
	}

	@Test func noLinesIsOneEmptyChunk() throws {
		let chunks = TranscriptChunk.forNearby(owner: "o", session: "s", startLine: 12, firstLine: 4, lines: [])
		#expect(chunks.count == 1)
		#expect(chunks[0].startLine == 12 && chunks[0].lineCount == 0 && chunks[0].firstLine == 4)
	}
}
