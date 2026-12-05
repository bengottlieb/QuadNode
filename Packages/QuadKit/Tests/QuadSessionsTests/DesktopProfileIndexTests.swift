import Foundation
import Testing
@testable import QuadSessions

struct DesktopProfileIndexTests {
	private let session = SessionSummary(id: "shared", fileURL: URL(filePath: "/dev/null"), modified: .now)

	private func save(_ id: String, in profile: URL, archived: Bool = false) throws {
		let org = profile.appending(path: "claude-code-sessions/account/org")
		try FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
		let record = #"{"sessionId":"\#(id)","cliSessionId":"shared","isArchived":\#(archived)}"#
		try Data(record.utf8).write(to: org.appending(path: "\(id).json"))
	}

	@Test func discoversAllKnownProfilesAndRetainsDifferentLocalIds() throws {
		let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
		defer { try? FileManager.default.removeItem(at: root) }
		let standard = root.appending(path: "Claude"), keeper = root.appending(path: "claude-keeper/instances/work")
		let custom = root.appending(path: "Elsewhere/Custom")
		try save("local_standard", in: standard, archived: true)
		try save("local_keeper", in: keeper)
		try save("local_custom", in: custom)
		try save("local_unrelated", in: root.appending(path: "UnknownApp"))
		let index = DesktopAppLink.index(applicationSupport: root, runningProfiles: [custom, keeper])
		let choices = DesktopAppLink.destinations(for: session, index: index)
		#expect(choices.count == 3)
		#expect(Set(choices.map(\.url.lastPathComponent)) == ["local_standard", "local_keeper", "local_custom"])
		#expect(choices.first { $0.url.lastPathComponent == "local_keeper" }?.profileDirectory?.lastPathComponent == "work")
		#expect(!DesktopAppLink.isArchived(for: session, index: index))

		var active = session
		active.desktopHostSessionIds = ["local_standard"]
		#expect(DesktopAppLink.isArchived(for: active, index: index))
		#expect(DesktopAppLink.destinations(for: active, index: index).map(\.url.lastPathComponent) == ["local_standard"])
		active.desktopHostSessionIds.insert("local_keeper")
		#expect(!DesktopAppLink.isArchived(for: active, index: index))
		#expect(Set(DesktopAppLink.destinations(for: active, index: index).map(\.url.lastPathComponent)) == ["local_keeper", "local_standard"])
	}

	@Test func runningProfileWithTrailingSlashIsIndexedOnce() throws {
		// Under /private/var (no symlink to resolve, unlike /var), so resolving keeps each spelling's trailing slash.
		let root = URL(filePath: "/private" + FileManager.default.temporaryDirectory.path, directoryHint: .isDirectory).appending(path: UUID().uuidString, directoryHint: .isDirectory)
		defer { try? FileManager.default.removeItem(at: root) }
		let standard = root.appending(path: "Claude")
		try save("local_standard", in: standard)
		let running = URL(filePath: standard.path + "/", directoryHint: .isDirectory)
		let index = DesktopAppLink.index(applicationSupport: root, runningProfiles: [running])
		#expect(index["shared"]?.count == 1)
		let choices = DesktopAppLink.destinations(for: session, index: index)
		#expect(choices.map(\.url.lastPathComponent) == ["local_standard"])
		#expect(choices.first?.profileDirectory?.lastPathComponent == "Claude")
		var active = session
		active.desktopHostSessionIds = ["local_standard"]
		#expect(DesktopAppLink.destinations(for: active, index: index).first?.profileDirectory?.lastPathComponent == "Claude")
	}

	@Test func sharedLocalIdCanUseTheChooserAndPositiveLiveEvidenceDisambiguates() throws {
		let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
		defer { try? FileManager.default.removeItem(at: root) }
		let standard = root.appending(path: "Claude"), keeper = root.appending(path: "claude-keeper/instances/work")
		try save("local_both", in: standard, archived: true)
		try save("local_both", in: keeper, archived: true)
		let index = DesktopAppLink.index(applicationSupport: root, runningProfiles: [])
		let link = try #require(DesktopAppLink.url(hostSessionId: "local_both"))
		#expect(DesktopAppLink.isArchived(for: session, index: index))
		#expect(DesktopAppLink.destinations(for: session, index: index) == [.init(url: link)])
		let kept = DesktopAppLink.destinations(cliSessionId: session.id, profileDirectory: keeper, index: index)
		#expect(kept.count == 1)
		#expect(kept.first?.profileDirectory?.lastPathComponent == "work")
		let newHost = try #require(DesktopAppLink.url(hostSessionId: "local_new"))
		#expect(DesktopAppLink.destinations(cliSessionId: session.id, hostSessionId: "local_new", index: index) == [.init(url: newHost)])
		#expect(DesktopAppLink.destinations(cliSessionId: session.id, hostSessionId: "local_new", profileDirectory: keeper, index: index) == [.init(url: newHost, profileDirectory: keeper)])
		#expect(DesktopAppLink.destinations(cliSessionId: session.id, profileDirectory: root, index: index).isEmpty)
	}

	@Test func listingRetainsEveryLiveHostEvenWhenPrimaryOwnerIsTerminal() async throws {
		let fake = try FakeClaudeDirectory()
		defer { fake.remove() }
		try fake.writeTranscript(session.id, lines: [TranscriptBuilder.user("u", parent: nil, "First")])
		let pid = ProcessInfo.processInfo.processIdentifier
		let records = [
			#"{"pid":\#(pid),"sessionId":"shared","entrypoint":"cli","updatedAt":9}"#,
			#"{"pid":\#(getppid()),"sessionId":"shared","entrypoint":"claude-desktop","hostSessionId":"local_work","updatedAt":2}"#,
			#"{"pid":1,"sessionId":"shared","entrypoint":"claude-desktop","hostSessionId":"local_personal","updatedAt":1}"#
		]
		for (index, record) in records.enumerated() {
			try Data(record.utf8).write(to: fake.root.appending(path: "sessions/\(index).json"))
		}
		let listed = try #require(try await fake.store.sessions().first)
		#expect(listed.owner?.entrypoint == "cli")
		#expect(listed.desktopHostSessionIds == ["local_work", "local_personal"])
		#expect(Set(DesktopAppLink.destinations(for: listed, index: [:]).map(\.url.lastPathComponent)) == listed.desktopHostSessionIds)
	}
}
