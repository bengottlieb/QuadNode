import Foundation
import Testing
@testable import QuadSessions

/// The desktop app's `spawnedFrom`: read tolerantly, then mapped to the parent's CLI session id.
struct DesktopParentTests {
	@Test func readsSpawnedFromAndMapsItToTheParentsCLIId() throws {
		let root = FileManager.default.temporaryDirectory.appending(path: "desktop-parent-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: root) }
		let org = root.appending(path: "account/org")
		try FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
		func write(_ id: String, _ json: String) throws {
			try Data(#"{"sessionId":"\#(id)",\#(json)}"#.utf8).write(to: org.appending(path: "\(id).json"))
		}
		try write("local_parent", #""cliSessionId":"parent-cli""#)
		try write("local_child", #""cliSessionId":"child-cli","spawnedFrom":{"sessionId":"local_parent","taskId":"task_1","sideSession":true}"#)
		try write("local_garbled", #""cliSessionId":"garbled-cli","spawnedFrom":"local_parent""#)
		try write("local_noid", #""cliSessionId":"noid-cli","spawnedFrom":{"title":"x"}"#)
		try write("local_unsafe", #""cliSessionId":"unsafe-cli","spawnedFrom":{"sessionId":"../local_parent"}"#)
		try write("local_unknown", #""cliSessionId":"unknown-cli","spawnedFrom":{"sessionId":"local_missing"}"#)
		try write("local_self", #""cliSessionId":"self-cli","spawnedFrom":{"sessionId":"local_self"}"#)
		let index = DesktopAppLink.index(directory: root)
		#expect(index.count == 7)
		#expect(index["child-cli"]?.first?.parentDesktopId == "local_parent")
		#expect(index["garbled-cli"]?.first?.parentDesktopId == nil)
		#expect(index["unsafe-cli"]?.first?.parentDesktopId == nil)
		#expect(DesktopAppLink.parentIDs(index: index) == ["child-cli": "parent-cli"])
	}

	@Test func disagreeingRecordsNameNoParent() {
		let index: DesktopAppLink.Index = [
			"a": [.init(desktopId: "local_a")], "b": [.init(desktopId: "local_b")],
			"c": [.init(desktopId: "local_c1", parentDesktopId: "local_a"), .init(desktopId: "local_c2", parentDesktopId: "local_a")],
			"d": [.init(desktopId: "local_d1", parentDesktopId: "local_a"), .init(desktopId: "local_d2", parentDesktopId: "local_b")],
		]
		#expect(DesktopAppLink.parentIDs(index: index) == ["c": "a"])
	}
}
