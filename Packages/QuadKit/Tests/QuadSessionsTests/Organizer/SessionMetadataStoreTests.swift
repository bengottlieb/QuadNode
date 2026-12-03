import Foundation
import Testing
@testable import QuadSessions

@MainActor struct SessionMetadataStoreTests {
	let directory = FileManager.default.temporaryDirectory.appending(path: "MetadataStoreTests-\(UUID().uuidString)/QuadNode")

	@Test func roundTripsThroughTheFile() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let store = SessionMetadataStore(directory: directory)
		#expect(store.entries.isEmpty && store.lastError == nil)
		store.setTags([" ui ", "bug", ""], for: "a")
		store.setTags(["ui"], for: "b")
		store.togglePin("b")
		store.toggleDone("c", now: Sample.now)
		#expect(store.tags(for: "a") == ["ui", "bug"])
		#expect(store.allTags == ["ui", "bug"])

		let reloaded = SessionMetadataStore(directory: directory)
		#expect(reloaded.entries == store.entries)
		#expect(reloaded.metadata(for: "b").isPinned)
		#expect(reloaded.metadata(for: "c") == SessionMetadata(isDone: true, doneAt: Sample.now))
		#expect(reloaded.metadata(for: "missing") == SessionMetadata())
	}

	@Test func writesOneFileAtomicallyAndDropsClearedEntries() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let store = SessionMetadataStore(directory: directory)
		store.togglePin("a")
		store.toggleDone("b", now: Sample.now)
		store.toggleDone("b", now: Sample.now)
		#expect(store.metadata(for: "b") == SessionMetadata())
		let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
		#expect(files == [SessionMetadataStore.fileName])
		let json = try JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: SessionMetadataStore.fileName))) as? [String: Any]
		#expect(json?["version"] as? Int == 1)
		#expect((json?["sessions"] as? [String: Any])?.keys.sorted() == ["a"])
	}

	@Test func toleratesUnknownFieldsAndMovesAnUnreadableFileAside() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		let url = directory.appending(path: SessionMetadataStore.fileName)
		try Data(#"{"version":2,"extra":true,"sessions":{"a":{"tags":["x"],"isPinned":"yes","color":"red"}}}"#.utf8).write(to: url)
		#expect(SessionMetadataStore(directory: directory).metadata(for: "a") == SessionMetadata(tags: ["x"]))

		try Data("not json".utf8).write(to: url)
		let store = SessionMetadataStore(directory: directory)
		#expect(store.entries.isEmpty && store.lastError != nil)
		#expect(FileManager.default.fileExists(atPath: url.path + ".unreadable"))
	}

	@Test func hiddenRoundTripsTogglesAndIsWorthStoring() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		#expect(!SessionMetadata(isHidden: true).isEmpty)
		let store = SessionMetadataStore(directory: directory)
		store.toggleHidden("a")
		#expect(store.metadata(for: "a") == SessionMetadata(isHidden: true))
		#expect(SessionMetadataStore(directory: directory).metadata(for: "a").isHidden)
		let json = try JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: SessionMetadataStore.fileName))) as? [String: Any]
		#expect(((json?["sessions"] as? [String: Any])?["a"] as? [String: Any])?["isHidden"] as? Bool == true)
		store.toggleHidden("a")
		#expect(store.entries.isEmpty)
		#expect(SessionMetadataStore(directory: directory).entries.isEmpty)
	}

	@Test func hiddenDecodesTolerantly() throws {
		let decode = { (json: String) in try JSONDecoder().decode(SessionMetadata.self, from: Data(json.utf8)) }
		#expect(try !decode(#"{"isDone":true}"#).isHidden)
		#expect(try !decode(#"{"isHidden":"yes"}"#).isHidden)
		#expect(try decode(#"{"isHidden":true}"#).isHidden)
	}

	@Test func removeForgetsTheSession() {
		let store = SessionMetadataStore(entries: ["a": SessionMetadata(tags: ["t"], isHidden: true), "b": SessionMetadata(isPinned: true)])
		store.remove("a")
		store.remove("missing")
		#expect(store.entries == ["b": SessionMetadata(isPinned: true)])
	}

	@Test func inMemoryStoreWritesNothing() {
		let store = SessionMetadataStore(entries: ["a": SessionMetadata(tags: ["t"])])
		store.togglePin("a")
		#expect(store.fileURL == nil)
		#expect(store.metadata(for: "a") == SessionMetadata(tags: ["t"], isPinned: true))
	}
	@Test func deferredStoreReadsOnLoadAndKeepsEarlierChanges() async throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		SessionMetadataStore(directory: directory).setTags(["x"], for: "a")
		let store = SessionMetadataStore(deferredDirectory: directory)
		#expect(store.entries.isEmpty && !store.isLoaded)
		store.togglePin("b")
		#expect(SessionMetadataStore(directory: directory).metadata(for: "b") == SessionMetadata())
		await store.load()
		#expect(store.metadata(for: "a") == SessionMetadata(tags: ["x"]))
		#expect(store.metadata(for: "b").isPinned)
		#expect(SessionMetadataStore(directory: directory).entries == store.entries)
	}
}
