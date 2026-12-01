import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// The desktop app's `local_…` id for a session (live record, then the desktop app's session files) and its link.
struct DesktopAppLinkTests {
	private let cliId = "6c4a4406-6be8-4ec0-8345-f7c357fa5965"
	private let hostId = "local_5e0ff592-d3e5-44bb-a00b-9810d3807bf9"

	private func session(owner: String? = nil) throws -> SessionSummary {
		let record = try owner.map { try JSONLines.decode(LiveSessionRecord.self, from: $0) }
		return SessionSummary(id: cliId, fileURL: URL(filePath: "/dev/null"), modified: .now, owner: record)
	}

	@Test func theLiveRecordWins() throws {
		let live = try session(owner: #"{"pid":1,"sessionId":"\#(cliId)","entrypoint":"claude-desktop","hostSessionId":"\#(hostId)"}"#)
		#expect(DesktopAppLink.hostSessionId(for: live, index: [cliId: [.init(desktopId: "local_other")]]) == hostId)
	}

	@Test func aStoredSessionFallsBackToTheIndex() throws {
		let terminal = try session(owner: #"{"pid":1,"sessionId":"\#(cliId)","entrypoint":"cli"}"#)
		#expect(DesktopAppLink.hostSessionId(for: terminal, index: [:]) == nil)
		#expect(DesktopAppLink.hostSessionId(for: try session(), index: [cliId: [.init(desktopId: hostId)]]) == hostId)
		#expect(DesktopAppLink.hostSessionId(for: try session(), index: ["another": [.init(desktopId: hostId)]]) == nil)
		#expect(DesktopAppLink.hostSessionId(for: try session(), index: [cliId: [.init(desktopId: "local_../../x")]]) == nil)
	}

	@Test func buildsTheLinkOnlyForPlainLocalIds() {
		#expect(DesktopAppLink.url(hostSessionId: hostId)?.absoluteString == "claude://claude.ai/epitaxy/\(hostId)")
		#expect(DesktopAppLink.url(hostSessionId: "local_") == nil)
		#expect(DesktopAppLink.url(hostSessionId: "abc") == nil)
		#expect(DesktopAppLink.url(hostSessionId: "local_a/b?c") == nil)
	}

	@Test func indexesTheDesktopAppsSessionFiles() throws {
		let root = FileManager.default.temporaryDirectory.appending(path: "desktop-index-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: root) }
		let org = root.appending(path: "account/org")
		try FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
		try Data(#"{"sessionId":"\#(hostId)","cliSessionId":"\#(cliId)","title":"x"}"#.utf8).write(to: org.appending(path: "\(hostId).json"))
		try Data(#"{"sessionId":"local_b","title":"no cli id"}"#.utf8).write(to: org.appending(path: "local_b.json"))
		try Data("not json".utf8).write(to: org.appending(path: "local_c.json"))
		try Data(#"{"sessionId":"local_d","cliSessionId":"other"}"#.utf8).write(to: org.appending(path: "notes.json"))
		try Data(#"{"sessionId":"local_wrong","cliSessionId":"other"}"#.utf8).write(to: org.appending(path: "local_mismatch.json"))
		try FileManager.default.createSymbolicLink(at: org.appending(path: "local_d.json"), withDestinationURL: org.appending(path: "notes.json"))
		#expect(DesktopAppLink.index(directory: root) == [cliId: [.init(desktopId: hostId, profileDirectory: root.deletingLastPathComponent())]])
		#expect(DesktopAppLink.index(directory: root.appending(path: "missing")).isEmpty)
	}

	@Test func indexReadsTheArchivedFlag() throws {
		let root = FileManager.default.temporaryDirectory.appending(path: "desktop-archived-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: root) }
		let org = root.appending(path: "account/org")
		try FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
		try Data(#"{"sessionId":"local_a","cliSessionId":"a","isArchived":true,"archiveSetAtMs":1}"#.utf8).write(to: org.appending(path: "local_a.json"))
		try Data(#"{"sessionId":"local_b","cliSessionId":"b","isArchived":false}"#.utf8).write(to: org.appending(path: "local_b.json"))
		try Data(#"{"sessionId":"local_c","cliSessionId":"c"}"#.utf8).write(to: org.appending(path: "local_c.json"))
		let index = DesktopAppLink.index(directory: root)
		#expect(index["a"] == [.init(desktopId: "local_a", isArchived: true, profileDirectory: root.deletingLastPathComponent())])
		#expect(index["b"]?.first?.isArchived == false)
		#expect(index["c"]?.first?.isArchived == false)
	}
}
