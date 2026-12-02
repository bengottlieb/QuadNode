import Foundation
import QuadSessions
import SwiftUI
import Testing
@testable import QuadUI

@MainActor struct DesktopSessionOpeningTests {
	@Test func clickUsesCurrentDesktopIDInsteadOfDisplayedSnapshot() async {
		let workspace = Workspace(store: DemoSessionStore())
		let id = "demo-approve"
		workspace.desktopSessions[id] = [.init(desktopId: "local_old")]
		let hosted = HostedSession(workingDirectory: nil, resumedSessionId: id)
		workspace.add(hosted)
		#expect(workspace.selectedDesktopSessionID == id)

		var opened: [URL] = []
		await workspace.openInDesktopApp(sessionID: id, openURL: OpenURLAction { url in
			opened.append(url)
			return .handled
		})
		#expect(opened.map(\.lastPathComponent) == ["local_00000000-0000-4000-8000-0000000000a2"])
		#expect(workspace.desktopChoices.isEmpty)
		#expect(workspace.desktopOpenError == nil)
	}

	#if os(macOS)
		@Test func conflictingIDsOfferBothChoicesAndAnExpiredMappingShowsAnError() async throws {
			let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
			let sessions = root.appending(path: "profile/claude-code-sessions")
			let org = sessions.appending(path: "account/org")
			try FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
			defer { try? FileManager.default.removeItem(at: root) }
			let ids = ["local_one", "local_two"]
			for id in ids {
				let data = try JSONEncoder().encode(["sessionId": id, "cliSessionId": "split"])
				try data.write(to: org.appending(path: "\(id).json"))
			}
			let workspace = Workspace(store: LocalSessionStore(claudeDirectory: root, desktopSessionsDirectory: sessions))
			var opened: [URL] = []
			let openURL = OpenURLAction { url in
				opened.append(url)
				return .handled
			}
			await workspace.openInDesktopApp(sessionID: "split", openURL: openURL)
			#expect(workspace.desktopChoices.map(\.url.lastPathComponent).sorted() == ids)
			#expect(opened.isEmpty)
			workspace.desktopChoices = []
			await workspace.openInDesktopApp(sessionID: "removed", openURL: openURL)
			#expect(workspace.desktopOpenError != nil)
			#expect(opened.isEmpty)
		}

		@Test func otherAccountRecordsKeepTheButtonButShowAnAccountError() async throws {
			let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
			let profile = root.appending(path: "tetricus")
			let sessions = profile.appending(path: "claude-code-sessions")
			let org = sessions.appending(path: "acct-a/org")
			try FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
			defer { try? FileManager.default.removeItem(at: root) }
			let data = try JSONEncoder().encode(["sessionId": "local_one", "cliSessionId": "moved"])
			try data.write(to: org.appending(path: "local_one.json"))
			try Data(#"{"lastKnownAccountUuid":"acct-b"}"#.utf8).write(to: profile.appending(path: "config.json"))
			let store = LocalSessionStore(claudeDirectory: root, desktopSessionsDirectory: sessions)
			let workspace = Workspace(store: store)
			workspace.desktopSessions = await store.desktopSessions()
			#expect(workspace.desktopSessionID(for: SessionSummary(id: "moved", fileURL: URL(filePath: "/dev/null"), modified: .now)) == "moved")
			var opened: [URL] = []
			await workspace.openInDesktopApp(sessionID: "moved", openURL: OpenURLAction { url in
				opened.append(url)
				return .handled
			})
			#expect(opened.isEmpty)
			#expect(workspace.desktopChoices.isEmpty)
			#expect(workspace.desktopOpenError?.contains("different account") == true)
			#expect(workspace.desktopOpenError?.contains("(tetricus)") == true)
		}
	#endif

	@Test func hostedSessionUsesAllLiveDesktopIDsWhenThereIsNoSavedRecord() {
		let workspace = Workspace(store: DemoSessionStore())
		var session = SessionSummary(id: "cli", fileURL: URL(filePath: "/dev/null"), modified: .now)
		let hosted = HostedSession(workingDirectory: nil, resumedSessionId: session.id)
		#expect(workspace.desktopSessionID(for: hosted) == nil)

		session.desktopHostSessionIds = ["local_one", "local_two"]
		workspace.allSessions = [session]
		#expect(workspace.desktopSessionID(for: session) == session.id)
		#expect(workspace.desktopSessionID(for: hosted) == session.id)
	}
}
