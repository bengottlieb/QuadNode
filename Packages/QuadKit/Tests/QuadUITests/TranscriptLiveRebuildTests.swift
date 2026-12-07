import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// A live session's transcript, tailed from a store whose tail keeps yielding entries (an agent mid-turn).
private struct SteadyTailStore: SessionStore {
	let interval: Duration

	func sessions() async throws -> [SessionSummary] { [] }
	func entries(for session: SessionSummary) async throws -> [TranscriptEntry] { [] }
	func liveSessions() async throws -> [LiveSessionRecord] { [] }

	/// One chained user entry every `interval`, until cancelled.
	func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> {
		AsyncThrowingStream { continuation in
			let task = Task {
				for index in 1... {
					let parent = index == 1 ? "null" : "\"u\(index - 1)\""
					let line = #"{"parentUuid":\#(parent),"isSidechain":false,"type":"user","uuid":"u\#(index)","timestamp":"2026-11-30T11:00:01.000Z","sessionId":"s","message":{"role":"user","content":"Prompt \#(index)"}}"#
					continuation.yield(try JSONLines.decode(TranscriptEntry.self, from: Data(line.utf8)))
					try await Task.sleep(for: interval)
				}
			}
			continuation.onTermination = { _ in task.cancel() }
		}
	}
}

@MainActor struct TranscriptLiveRebuildTests {
	static func liveSession() throws -> SessionSummary {
		var session = SessionSummary(id: "s", fileURL: URL(filePath: "/dev/null"), modified: .now)
		session.owner = try JSONLines.decode(LiveSessionRecord.self, from: #"{"pid":1,"sessionId":"s"}"#)
		return session
	}

	/// Entries arriving faster than the debounce must not hold the view back: it catches up within a bounded time.
	@Test func entriesArrivingContinuouslyStillUpdateTheView() async throws {
		let model = TranscriptModel(session: try Self.liveSession(), store: SteadyTailStore(interval: .milliseconds(100)))
		let load = Task { await model.load() }
		defer { load.cancel() }
		let clock = ContinuousClock()
		let start = clock.now
		while model.fold.items.isEmpty, clock.now - start < .seconds(2) {
			try await Task.sleep(for: .milliseconds(20))
		}
		#expect(!model.fold.items.isEmpty, "no rebuild while entries kept arriving")
		#expect(clock.now - start < .seconds(1))
	}
}
