import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// `SessionSummary.modified` is the last timestamped entry, not the file date: the CLI appends untimestamped
/// metadata (`last-prompt`, `cost-state`, ...) to old transcripts.
struct SummaryDateTests {
	typealias B = TranscriptBuilder

	static func user(_ uuid: String, _ text: String, at timestamp: String) -> String {
		B.chained("user", uuid, parent: nil, ["message": ["role": "user", "content": text], "timestamp": timestamp])
	}

	static func summary(_ lines: [String], modified: Date) throws -> SessionSummary {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let url = try fake.writeTranscript("s", lines: lines, modified: modified)
		let size = try #require(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
		return try TranscriptScanner.summary(for: url, size: size, modified: modified)
	}

	@Test func untimestampedMetadataDoesNotMoveTheDate() throws {
		let lines = [Self.user("u1", "Start", at: "2026-09-26T11:58:00.000Z"), Self.user("u2", "More", at: "2026-09-26T11:59:00.032Z"), B.lastPrompt("More", leaf: "u2"), B.metadata("cost-state", ["totalCostUSD": 0.5])]
		let summary = try Self.summary(lines, modified: .now)
		#expect(summary.modified == TranscriptEnvelope.parseDate("2026-09-26T11:59:00.032Z"))
	}

	@Test func withoutTimestampsTheFileDateIsUsed() throws {
		let fileDate = Date(timeIntervalSince1970: 1_790_000_000)
		let summary = try Self.summary([B.customTitle("Untitled"), B.lastPrompt("Hi", leaf: "u1")], modified: fileDate)
		#expect(summary.modified == fileDate)
	}
}
