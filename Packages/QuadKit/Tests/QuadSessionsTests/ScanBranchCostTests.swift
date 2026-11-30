import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct ScanBranchCostTests {
	typealias B = TranscriptBuilder

	static func user(_ uuid: String, _ text: String, branch: String) -> String {
		B.chained("user", uuid, parent: nil, ["message": ["role": "user", "content": text], "gitBranch": branch])
	}

	static func cost(_ value: Double) -> String { B.metadata("cost-state", ["totalCostUSD": value, "totalDuration": 10]) }

	@Test func takesNewestBranchAndCostFromTheTail() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let lines = [Self.user("u1", "Start", branch: "main"), Self.cost(0.5), Self.user("u2", "Switch", branch: "feature/x"), Self.cost(1.25), Self.user("u3", #"say "gitBranch":"evil""#, branch: "HEAD"), B.lastPrompt("Switch", leaf: "u3")]
		try fake.writeTranscript("s", lines: lines)
		let summary = try #require(try await fake.store.sessions().first)
		#expect(summary.gitBranch == "feature/x")
		#expect(summary.costUSD == 1.25)
		#expect(summary.lastPrompt == "Switch")
	}

	@Test func outsideARepoThereIsNoBranchOrCost() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		try fake.writeTranscript("s", lines: [Self.user("u1", "Hi", branch: "HEAD"), Self.user("u2", "Again", branch: "HEAD")])
		let summary = try #require(try await fake.store.sessions().first)
		#expect(summary.gitBranch == nil)
		#expect(summary.costUSD == nil)
	}

	@Test func fallsBackToTheHeadBranch() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		let filler = (0..<1200).map { B.assistant("f\($0)", parent: nil, id: "m\($0)", String(repeating: "x", count: 500)) }
		try fake.writeTranscript("big", lines: [Self.user("u1", "Start", branch: "dev")] + filler)
		let summary = try #require(try await fake.store.sessions().first)
		#expect(summary.gitBranch == "dev")
	}

	@Test func realCostStateLineDecodes() throws {
		let line = #"{"type":"cost-state","sessionId":"f7ff50cd","totalCostUSD":0.005274020000000001,"totalAPIDuration":2508,"modelUsage":{"claude-haiku-5-5":{"inputTokens":3}}}"#
		var info = TranscriptScanner.TailInfo()
		#expect(TranscriptScanner.TailInfo.mightBeMetadata(Data(line.utf8)))
		info.absorb(try JSONLines.decode(TranscriptEntry.self, from: line))
		#expect(info.costUSD == 0.005274020000000001)
	}
}
