import Foundation
import Testing
import QuadModels
@testable import QuadUI

private actor SuspendedBackend: SessionBackend {
	nonisolated let messages = AsyncStream<StreamMessage> { _ in }
	private var startGate: CheckedContinuation<Void, Never>?
	var starting: Bool { startGate != nil }
	var sendCount = 0

	func start() async throws { await withCheckedContinuation { startGate = $0 } }
	func releaseStart() { startGate?.resume(); startGate = nil }
	func send(_ message: StdinMessage) async throws {
		sendCount += 1
		throw CocoaError(.fileWriteUnknown)
	}
	func interrupt() async throws {}
	func shutdown() async throws {}
	func exitProblem() async -> String? { nil }
}

@MainActor struct HostedStartupTests {
	@Test func earlyStopAndSendLeaveTheDraftAndNeverPublishReadiness() async throws {
		let hosted = HostedSession(workingDirectory: nil)
		let backend = SuspendedBackend()
		hosted.draft = "unsent"
		let starting = Task { await hosted.run(backend) }
		while !(await backend.starting) { await Task.yield() }
		#expect(!hosted.canSend)
		hosted.send()
		#expect(await hosted.stop())
		await backend.releaseStart()
		await starting.value
		#expect(!hosted.isProcessRunning)
		#expect(hosted.draft == "unsent")
		#expect(await backend.sendCount == 0)
	}

	@Test func aFailedWriteKeepsTheOriginalDraftAndAllowsRetry() async {
		let hosted = HostedSession(workingDirectory: nil)
		let backend = SuspendedBackend()
		let starting = Task { await hosted.run(backend) }
		while !(await backend.starting) { await Task.yield() }
		await backend.releaseStart()
		await starting.value
		hosted.draft = "  retry this  "
		#expect(hosted.canSend)
		hosted.send()
		hosted.send()
		await hosted.sendTask?.value
		#expect(await backend.sendCount == 1)
		#expect(hosted.draft == "  retry this  ")
		#expect(hosted.canSend)
		#expect(!hosted.fold.items.contains { $0.kind == .user("retry this") })
		await hosted.stop()
	}
}
