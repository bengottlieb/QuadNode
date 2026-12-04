import Foundation
import Testing
@testable import QuadSessions

struct NodeIdentityStoreTests {
	let directory = FileManager.default.temporaryDirectory.appending(path: "NodeIdentityStoreTests-\(UUID().uuidString)/QuadNode")

	@Test func generatesOnceAndStaysStable() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		let info = NodeIdentityStore(directory: directory).nodeInfo(appVersion: "1.2")
		#expect(UUID(uuidString: info.id) != nil)
		#expect(info.appVersion == "1.2" && !info.name.isEmpty)
		#expect(NodeIdentityStore(directory: directory).id() == info.id)
		#expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == [NodeIdentityStore.fileName])
	}

	@Test func replacesAnUnreadableFile() throws {
		defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		let store = NodeIdentityStore(directory: directory)
		for garbage in ["not json", #"{"id":"not-a-uuid"}"#, #"{"other":1}"#] {
			try Data(garbage.utf8).write(to: store.fileURL)
			let id = store.id()
			#expect(UUID(uuidString: id) != nil)
			#expect(store.id() == id)
		}
	}
}
