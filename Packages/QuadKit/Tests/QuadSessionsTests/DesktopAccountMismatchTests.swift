import Foundation
import Testing
@testable import QuadSessions

struct DesktopAccountMismatchTests {
	private let session = SessionSummary(id: "shared", fileURL: URL(filePath: "/dev/null"), modified: .now)

	private func save(_ id: String, in profile: URL, account: String) throws {
		let org = profile.appending(path: "claude-code-sessions/\(account)/org")
		try FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
		let record = #"{"sessionId":"\#(id)","cliSessionId":"shared"}"#
		try Data(record.utf8).write(to: org.appending(path: "\(id).json"))
	}

	private func signIn(_ profile: URL, account: String) throws {
		try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
		let config = #"{"oauth:tokenCache":"secret","lastKnownAccountUuid":"\#(account)"}"#
		try Data(config.utf8).write(to: profile.appending(path: "config.json"))
	}

	private func temporaryRoot() -> URL {
		FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
	}

	@Test func recordsFiledUnderAnotherAccountAreMarked() throws {
		let root = temporaryRoot()
		defer { try? FileManager.default.removeItem(at: root) }
		let other = root.appending(path: "Claude"), same = root.appending(path: "claude-keeper/instances/work")
		let unknown = root.appending(path: "claude-keeper/instances/fresh")
		try save("local_other", in: other, account: "acct-a")
		try signIn(other, account: "acct-b")
		try save("local_same", in: same, account: "acct-a")
		try signIn(same, account: "acct-a")
		try save("local_unknown", in: unknown, account: "acct-a")
		let records = DesktopAppLink.index(applicationSupport: root, runningProfiles: [])["shared"] ?? []
		let flags = Dictionary(uniqueKeysWithValues: records.map { ($0.desktopId, $0.isOtherAccount) })
		#expect(flags == ["local_other": true, "local_same": false, "local_unknown": false])
	}

	@Test func destinationsSkipOtherAccountRecordsButKeepUsableOnes() throws {
		let root = temporaryRoot()
		defer { try? FileManager.default.removeItem(at: root) }
		let other = root.appending(path: "Claude"), work = root.appending(path: "claude-keeper/instances/work")
		try save("local_other", in: other, account: "acct-a")
		try signIn(other, account: "acct-b")
		try save("local_work", in: work, account: "acct-a")
		let index = DesktopAppLink.index(applicationSupport: root, runningProfiles: [])
		let choices = DesktopAppLink.destinations(for: session, index: index)
		#expect(choices.map(\.url.lastPathComponent) == ["local_work"])
		#expect(choices.first?.profileDirectory?.lastPathComponent == "work")
		#expect(DesktopAppLink.otherAccountProfile(cliSessionId: "shared", index: index) == nil)
	}

	@Test func onlyOtherAccountRecordsYieldNoDestinations() throws {
		let root = temporaryRoot()
		defer { try? FileManager.default.removeItem(at: root) }
		let other = root.appending(path: "tetricus")
		try save("local_other", in: other, account: "acct-a")
		try signIn(other, account: "acct-b")
		let index = DesktopAppLink.index(applicationSupport: root, runningProfiles: [other])
		#expect(DesktopAppLink.destinations(for: session, index: index).isEmpty)
		#expect(DesktopAppLink.otherAccountProfile(cliSessionId: "shared", index: index)?.lastPathComponent == "tetricus")
		#expect(DesktopAppLink.otherAccountProfile(cliSessionId: "missing", index: index) == nil)
		#if os(macOS)
			let route = DesktopAppResolution.resolve(sessionID: "shared", owners: [], index: index, unverifiedHosts: ["local_legacy"])
			guard case .otherAccount(let profile) = route else { Issue.record("Expected an account mismatch"); return }
			#expect(profile.lastPathComponent == "tetricus")
		#endif
	}
}
