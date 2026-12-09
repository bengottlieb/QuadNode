import Foundation
import Testing
@testable import QuadModels

/// `joinedLines` replaced the generic `joined(separator:)` for speed; line indexes count every line, empty ones too
/// (docs/protocol.md §6), so the bytes must be exactly the same or a follower's mirror drifts from the owner's file.
struct JoinedLinesTests {
	private let lines = [Data("{\"a\":1}".utf8), Data(), Data("{\"b\":2}".utf8), Data()]

	@Test func matchesTheGenericJoinIncludingEmptyLines() {
		#expect(lines.joinedLines() == Data(lines.joined(separator: [UInt8(ascii: "\n")])))
		#expect(lines.joinedLines(terminated: true) == Data(lines.joined(separator: [UInt8(ascii: "\n")])) + Data([UInt8(ascii: "\n")]))
		#expect(lines[1...].joinedLines() == Data("\n{\"b\":2}\n".utf8))
	}

	@Test func nothingJoinsToNothing() {
		#expect([Data]().joinedLines().isEmpty)
		#expect([Data]().joinedLines(terminated: true).isEmpty)
	}

	@Test func aChunkStillCarriesEveryLine() throws {
		let chunk = TranscriptChunk(ownerNodeID: "o", sessionID: "s", startLine: 3, firstLine: 0, lines: lines)
		#expect(try chunk.lines() == lines)
	}
}
