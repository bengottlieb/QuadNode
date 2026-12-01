import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// A backend whose process "exits" as soon as it starts, cleanly or with `problem`.
private actor ExitingBackend: SessionBackend {
	nonisolated let messages = AsyncStream<StreamMessage> { $0.finish() }
	let problem: String?

	init(problem: String?) {
		self.problem = problem
	}

	func start() async throws {}
	func send(_ message: StdinMessage) async throws {}
	func interrupt() async throws {}
	func shutdown() async {}
	func exitProblem() async -> String? { problem }
}

private struct EmptyStore: SessionStore {
	func sessions() async throws -> [SessionSummary] { [] }
	func entries(for session: SessionSummary) async throws -> [TranscriptEntry] { [] }
	func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> { AsyncThrowingStream { $0.finish() } }
	func liveSessions() async throws -> [LiveSessionRecord] { [] }
}

@MainActor struct HostedSessionExitTests {
	@Test func cleanExitRemovesTheHostedSession() async throws {
		let workspace = Workspace(store: EmptyStore())
		let hosted = HostedSession(workingDirectory: nil)
		workspace.add(hosted)
		await hosted.run(ExitingBackend(problem: nil))
		try await waitUntil { workspace.hostedSessions.isEmpty }
		#expect(hosted.exitError == nil)
	}

	@Test func cleanExitLeavesAnUnsentDraftAvailable() async throws {
		let workspace = Workspace(store: EmptyStore())
		let hosted = HostedSession(workingDirectory: nil)
		hosted.draft = "not sent"
		workspace.add(hosted)
		await hosted.run(ExitingBackend(problem: nil))
		try await waitUntil { hosted.exitError != nil }
		#expect(workspace.selectedHostedSession === hosted)
		#expect(hosted.draft == "not sent")
	}

	@Test func errorExitKeepsTheHostedSessionMarkedExited() async throws {
		let workspace = Workspace(store: EmptyStore())
		let hosted = HostedSession(workingDirectory: nil)
		workspace.add(hosted)
		await hosted.run(ExitingBackend(problem: "The agent exited with status 1."))
		try await waitUntil { hosted.exitError != nil }
		#expect(workspace.hostedSessions.map(\.id) == [hosted.id])
		#expect(hosted.fold.items.contains { $0.kind == .error("The agent exited with status 1.") })
		await workspace.remove(hosted)
		#expect(workspace.hostedSessions.isEmpty)
	}

	private func waitUntil(_ condition: () -> Bool) async throws {
		for _ in 0..<200 where !condition() {
			try await Task.sleep(for: .milliseconds(10))
		}
		#expect(condition())
	}
}
