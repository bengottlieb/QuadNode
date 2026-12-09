import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

#if os(macOS)
	/// A stored session shown while no process has it open: a process that opens it later appends turns, which must show.
	@MainActor struct TranscriptOwnerlessTailTests {
		static func line(_ index: Int) -> String {
			let parent = index == 1 ? "null" : "\"u\(index - 1)\""
			return #"{"parentUuid":\#(parent),"isSidechain":false,"type":"user","uuid":"u\#(index)","timestamp":"2026-11-30T11:00:01.000Z","sessionId":"s","message":{"role":"user","content":"Prompt \#(index)"}}"# + "\n"
		}

		@Test func entriesAppendedAfterLoadShowWithoutAnOwner() async throws {
			let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
			try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
			defer { try? FileManager.default.removeItem(at: folder) }
			let file = folder.appending(path: "s.jsonl")
			try Data(Self.line(1).utf8).write(to: file)
			let session = SessionSummary(id: "s", fileURL: file, modified: .now)
			#expect(session.owner == nil)

			let model = TranscriptModel(session: session, store: LocalSessionStore(claudeDirectory: folder))
			let load = Task { await model.load() }
			defer { load.cancel() }
			let clock = ContinuousClock()
			let start = clock.now
			while model.isLoading, clock.now - start < .seconds(2) { try await Task.sleep(for: .milliseconds(20)) }
			let shown = model.fold.items.count
			#expect(shown > 0)

			let handle = try FileHandle(forWritingTo: file)
			try handle.seekToEnd()
			try handle.write(contentsOf: Data(Self.line(2).utf8))
			try handle.close()

			while model.fold.items.count == shown, clock.now - start < .seconds(5) { try await Task.sleep(for: .milliseconds(50)) }
			#expect(model.fold.items.count > shown, "a turn appended after load never showed")
		}
	}
#endif
