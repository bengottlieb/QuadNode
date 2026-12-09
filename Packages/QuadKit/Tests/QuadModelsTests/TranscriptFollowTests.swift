import Foundation
import Testing
@testable import QuadModels

/// The follow wire values and line fitting (docs/protocol.md §6).
struct TranscriptFollowTests {
	/// A user entry carrying a tool result with an inline base64 image of `bytes` characters.
	private func imageLine(bytes: Int) -> Data {
		let image = String(repeating: "QUJD", count: bytes / 4)
		let line = #"{"type":"user","uuid":"u1","parentUuid":"a1","sessionId":"s","timestamp":"2026-11-30T10:00:00.000Z","isSidechain":false,"message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_1","content":[{"type":"image","source":{"type":"base64","media_type":"image/png","data":"\#(image)"}}]}]}}"#
		return Data(line.utf8)
	}

	@Test func smallLinesAreUntouched() {
		let line = Data(#"{"type":"user","uuid":"u1","message":{"role":"user","content":"hi / there"}}"#.utf8)
		#expect(TranscriptLine.fitted(line, budget: 1_000) == line)
		#expect(TranscriptLine.fitted(Data(), budget: 10) == Data())
	}

	@Test func oversizedLineShrinksAndStillDecodes() throws {
		let line = imageLine(bytes: 2_400_000)
		let budget = 256 << 10
		let fitted = TranscriptLine.fitted(line, budget: budget)
		#expect(fitted.count <= budget)
		#expect(fitted.count > budget / 4)
		_ = try JSONSerialization.jsonObject(with: fitted)
		let entry = try JSONLines.decode(TranscriptEntry.self, from: fitted)
		guard case .user(let message) = entry else { Issue.record("not a user entry: \(entry)"); return }
		#expect(message.envelope.uuid == "u1")
		#expect(message.envelope.parentUuid == "a1")
		#expect(String(decoding: fitted, as: UTF8.self).contains("[truncated "))
	}

	@Test func lineThatIsNotJSONBecomesAPlaceholder() throws {
		let fitted = TranscriptLine.fitted(Data(String(repeating: "x", count: 5_000).utf8), budget: 1_000)
		#expect(fitted.count <= 1_000)
		#expect(try JSONLines.decode(TranscriptEntry.self, from: fitted).type == "truncated-line")
	}

	@Test func chunkRoundTripsItsLines() throws {
		let lines = [Data(#"{"a":1}"#.utf8), Data(), Data(#"{"b":"x\/y"}"#.utf8)]
		let chunk = TranscriptChunk(ownerNodeID: "owner", sessionID: "s", startLine: 7, firstLine: 3, lines: lines)
		#expect(chunk.lineCount == 3 && chunk.endLine == 10)
		let decoded = try TranscriptChunk.decode(chunk.encoded())
		#expect(decoded == chunk)
		#expect(try decoded.lines() == lines)
		let empty = TranscriptChunk(ownerNodeID: "owner", sessionID: "s", startLine: 4, firstLine: 4, lines: [])
		#expect(try empty.lines().isEmpty && empty.payload.isEmpty)
		#expect(try TranscriptChunk(ownerNodeID: "o", sessionID: "s", startLine: 0, firstLine: 0, lines: [Data()]).lines() == [Data()])
	}

	@Test func chunkWithTheWrongLineCountFailsToRead() throws {
		var chunk = TranscriptChunk(ownerNodeID: "owner", sessionID: "s", startLine: 0, firstLine: 0, lines: [Data("a".utf8)])
		chunk.lineCount = 2
		#expect(throws: (any Error).self) { try chunk.lines() }
	}

	@Test func followDecodesTolerantly() throws {
		let follow = TranscriptFollow(followerNodeID: "f", ownerNodeID: "o", sessionID: "s", cursor: 12, sentAt: Date(timeIntervalSince1970: 1_800_000_000))
		#expect(try TranscriptFollow.decode(follow.encoded()) == follow)
		let sparse = try TranscriptFollow.decode(Data(#"{"followerNodeID":"f","ownerNodeID":"o","sessionID":"s","cursor":-3,"extra":true}"#.utf8))
		#expect(sparse.cursor == nil && !sparse.isStopped)
		#expect(throws: (any Error).self) { try TranscriptFollow.decode(Data(#"{"ownerNodeID":"o","sessionID":"s"}"#.utf8)) }
		#expect(throws: (any Error).self) { try TranscriptChunk.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","startLine":-1}"#.utf8)) }
		#expect(try TranscriptUnavailable.decode(TranscriptUnavailable(ownerNodeID: "o", sessionID: "s").encoded()).sessionID == "s")
	}

	/// `formats` is left out when empty, so an older owner sees the marker it knows; missing or garbled reads as none.
	@Test func followFormatsAreOptional() throws {
		let plain = TranscriptFollow(followerNodeID: "f", ownerNodeID: "o", sessionID: "s", cursor: nil, sentAt: Date(timeIntervalSince1970: 1_800_000_000))
		#expect(!String(decoding: try plain.encoded(), as: UTF8.self).contains("formats"))
		#expect(try TranscriptFollow.decode(plain.encoded()) == plain)
		var declared = plain
		declared.formats = TranscriptFollow.readableFormats
		#expect(String(decoding: try declared.encoded(), as: UTF8.self).contains(#""formats":["codex"]"#))
		#expect(try TranscriptFollow.decode(declared.encoded()).formats == ["codex"])
		#expect(try TranscriptFollow.decode(Data(#"{"followerNodeID":"f","ownerNodeID":"o","sessionID":"s"}"#.utf8)).formats.isEmpty)
		#expect(try TranscriptFollow.decode(Data(#"{"followerNodeID":"f","ownerNodeID":"o","sessionID":"s","formats":7}"#.utf8)).formats.isEmpty)
	}
}
