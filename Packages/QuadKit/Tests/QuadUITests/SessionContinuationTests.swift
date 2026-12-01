#if os(macOS)
	import Foundation
	import Testing
	import QuadModels
	import QuadSessions
	@testable import QuadUI

	private actor ContinuationStore: SessionStore {
		let summary: SessionSummary
		let ownerOnSecondRead: Bool
		let recentlyStopped: Bool
		var reads = 0
		var lists = 0
		var waiting: CheckedContinuation<Void, Never>?

		init(fileURL: URL, ownerOnSecondRead: Bool = false, recentlyStopped: Bool = false) {
			summary = SessionSummary(id: "fixture", fileURL: fileURL, cwd: fileURL.appending(path: "missing-directory").path, modified: .now)
			self.ownerOnSecondRead = ownerOnSecondRead
			self.recentlyStopped = recentlyStopped
		}

		func sessions() async throws -> [SessionSummary] {
			lists += 1
			var result = summary
			if recentlyStopped || (ownerOnSecondRead && lists > 1) {
				result.owner = try JSONLines.decode(LiveSessionRecord.self, from: #"{"pid":1,"sessionId":"fixture"}"#)
			}
			return [result]
		}

		func processStatuses(for sessions: [SessionSummary]) async -> [String: SessionProcessStatus] {
			let owner = SessionProcessStatus.Owner(app: .terminal, pid: 1, isGuarded: true)
			return [summary.id: SessionProcessStatus(phase: lists == 1 ? .idle : .inFlight, owner: owner)]
		}

		func entries(for session: SessionSummary) async throws -> [TranscriptEntry] {
			reads += 1
			if ownerOnSecondRead && reads == 1 { await withCheckedContinuation { waiting = $0 } }
			return []
		}

		func releaseHistory() { waiting?.resume(); waiting = nil }
		nonisolated func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> { AsyncThrowingStream { $0.finish() } }
		func liveSessions() async throws -> [LiveSessionRecord] { [] }
	}

	private struct UnstoppableBackend: SessionBackend {
		let messages = AsyncStream<StreamMessage> { _ in }
		func start() async throws {}
		func send(_ message: StdinMessage) async throws {}
		func interrupt() async throws {}
		func shutdown() async throws { throw CocoaError(.fileWriteUnknown) }
		func exitProblem() async -> String? { nil }
	}

	@MainActor struct SessionContinuationTests {
		@Test func reservesDuringHistoryReadAndRechecksOwnershipAfterward() async throws {
			let store = ContinuationStore(fileURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString), ownerOnSecondRead: true)
			let workspace = Workspace(store: store)
			let resume = Task { await workspace.resume(store.summary, fork: false) }
			for _ in 0..<200 where await store.waiting == nil { try await Task.sleep(for: .milliseconds(10)) }
			try #require(await store.waiting != nil)
			#expect(!workspace.canContinue(store.summary))
			await workspace.resume(store.summary, fork: false)
			await store.releaseHistory()
			await resume.value
			#expect(await store.reads == 1)
			#expect(await store.lists == 2)
			#expect(workspace.hostedSessions.isEmpty)
			#expect(workspace.takeOverRefusal != nil)
			#expect(workspace.openingSessionIDs.isEmpty)
		}

		@Test func shutdownFailurePreventsReloadForkAndClose() async {
			let store = ContinuationStore(fileURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
			let workspace = Workspace(store: store)
			let hosted = HostedSession(workingDirectory: nil, resumedSessionId: store.summary.id)
			hosted.draft = "still pending"
			workspace.add(hosted)
			await hosted.run(UnstoppableBackend())
			await workspace.reloadHostedSession(hosted)
			await workspace.forkHostedSession(hosted)
			await workspace.close(hosted)
			#expect(await store.lists == 0)
			#expect(workspace.selectedHostedSession === hosted)
			#expect(hosted.draft == "still pending")
		}

		@Test func recoveryRechecksAnOwnerSettlingAfterTheOldProcessStopped() async {
			let store = ContinuationStore(fileURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString), recentlyStopped: true)
			let workspace = Workspace(store: store)
			workspace.checksGuard = false
			workspace.isGuardInstalled = true
			let hosted = HostedSession(workingDirectory: nil, resumedSessionId: store.summary.id)
			hosted.draft = "please keep"
			workspace.add(hosted)
			await workspace.reloadHostedSession(hosted)
			#expect(await store.lists == 2)
			#expect(workspace.takeOverRefusal == TakeOverBlocker.working(app: "Terminal").message)
			#expect(hosted.draft == "please keep")
			#expect(workspace.selectedHostedSession === hosted)
		}

		@Test(arguments: [false, true]) func failedRepairPreservesHostedDraftAndPreventsHistoryRead(fork: Bool) async throws {
			// A directory cannot be opened as an appendable transcript.
			let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
			defer { try? FileManager.default.removeItem(at: directory) }
			let store = ContinuationStore(fileURL: directory)
			let workspace = Workspace(store: store)
			let hosted = HostedSession(workingDirectory: directory, resumedSessionId: store.summary.id)
			hosted.draft = "still here"
			workspace.add(hosted)
			if fork { await workspace.forkHostedSession(hosted) } else { await workspace.reloadHostedSession(hosted) }
			#expect(workspace.selectedHostedSession === hosted)
			#expect(hosted.draft == "still here")
			#expect(workspace.takeOverRefusal?.contains("repair") == true)
			#expect(await store.reads == 0)
		}
	}
#endif
