import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

private actor SilentBackend: SessionBackend {
	nonisolated let messages = AsyncStream<StreamMessage> { _ in }
	func start() async throws {}
	func send(_ message: StdinMessage) async throws {}
	func interrupt() async throws {}
	func shutdown() async throws {}
	func exitProblem() async -> String? { nil }
}

/// A hosted session's Needs You timer comes from its own approvals and refused prompts, without the status monitor.
@MainActor struct HostedWaitingTimerTests {
	private func ask(_ id: String, in hosted: HostedSession) throws {
		let line = #"{"type":"control_request","request_id":"\#(id)","request":{"subtype":"can_use_tool","tool_name":"Bash","tool_use_id":"\#(id)","input":{"command":"echo \#(id)"}}}"#
		hosted.fold.apply(try JSONLines.decode(StreamMessage.self, from: line))
	}

	@Test func theOldestPendingApprovalStartsTheWait() async throws {
		let hosted = HostedSession(workingDirectory: nil)
		await hosted.run(SilentBackend())
		#expect(hosted.processStatus().laneTimer(in: .needsYou) == nil)
		let before = Date.now
		try ask("a", in: hosted)
		let after = Date.now
		try await Task.sleep(for: .milliseconds(20))
		try ask("b", in: hosted)
		let first = try #require(hosted.fold.pendingApprovals.first?.receivedAt)
		#expect(first >= before && first <= after)
		#expect(hosted.processStatus().laneTimer(in: .needsYou) == .waiting(since: first))
		hosted.fold.resolveApproval("a")
		let second = try #require(hosted.fold.pendingApprovals.first?.receivedAt)
		#expect(second > first)
		#expect(hosted.processStatus().laneTimer(in: .needsYou) == .waiting(since: second))
		hosted.fold.resolveApproval("b")
		#expect(hosted.processStatus().waitingStartedAt == nil)
		await hosted.stop()
	}

	@Test func aRefusedPromptStartsTheWaitWhenNoApprovalIsPending() throws {
		var fold = TranscriptFold()
		#expect(fold.waitingSince == nil)
		fold.appendUserText("rm everything")
		let before = Date.now
		for message in try TranscriptFoldBlockedTests.blocked("No destructive prompts") { fold.apply(message) }
		let since = try #require(fold.waitingSince)
		#expect(since >= before && since <= .now)
	}

	@Test func anExactWaitingStartWinsOverTheOwnersAndTheLastActivity() {
		let start = Date(timeIntervalSince1970: 1_800_000_000)
		var status = SessionProcessStatus(phase: .waitingForYou, owner: .init(app: .quadNode, pid: 1, status: "waiting", statusSince: start))
		status.lastActivityAt = start.addingTimeInterval(-60)
		status.waitingStartedAt = start.addingTimeInterval(5)
		#expect(status.waitingSince == start.addingTimeInterval(5))
	}
}
