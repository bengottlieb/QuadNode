import Foundation
import Testing
import QuadModels
@testable import QuadSessions

@MainActor struct TranscriptModeMetadataTests {
	let directory = FileManager.default.temporaryDirectory.appending(path: "TranscriptModeMetadataTests-\(UUID().uuidString)/QuadNode")
	var url: URL { directory.appending(path: SessionMetadataStore.fileName) }

	@Test func roundTripsTheTranscriptMode() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let store = SessionMetadataStore(directory: directory)
		store.setTranscriptMode(.timeline, for: "a")
		store.setTags(["ui"], for: "b")
		let json = try #require(String(data: Data(contentsOf: url), encoding: .utf8))
		#expect(json.contains(#""transcriptMode" : "timeline""#))
		#expect(!json.contains("null"), "sessions without a view of their own store no field")

		let reloaded = SessionMetadataStore(directory: directory)
		#expect(reloaded.metadata(for: "a") == SessionMetadata(transcriptMode: .timeline))
		#expect(reloaded.metadata(for: "b").transcriptMode == nil)
	}

	@Test func clearingTheModeDropsAnOtherwiseEmptyEntry() {
		let store = SessionMetadataStore()
		store.setTranscriptMode(.changes, for: "a")
		#expect(store.entries.keys.sorted() == ["a"])
		store.setTranscriptMode(nil, for: "a")
		#expect(store.entries.isEmpty)
	}

	@Test func filesWithoutTheFieldOrWithAnUnknownModeLoad() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		try Data(#"{"version":1,"sessions":{"old":{"tags":["x"],"isDone":false,"isPinned":true},"new":{"tags":[],"transcriptMode":"hologram","isPinned":true}}}"#.utf8).write(to: url)
		let store = SessionMetadataStore(directory: directory)
		#expect(store.lastError == nil)
		#expect(store.metadata(for: "old") == SessionMetadata(tags: ["x"], isPinned: true))
		#expect(store.metadata(for: "new") == SessionMetadata(isPinned: true))
	}

	@Test func aModeChosenBeforeTheDeferredLoadIsKept() async throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		SessionMetadataStore(directory: directory).setTags(["x"], for: "a")
		let store = SessionMetadataStore(deferredDirectory: directory)
		store.setTranscriptMode(.outline, for: "a")
		await store.load()
		#expect(store.metadata(for: "a").transcriptMode == .outline)
		#expect(SessionMetadataStore(directory: directory).metadata(for: "a").transcriptMode == .outline)
	}
}
