import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// A session open in several apps: who counts as "also open", and the next-message-wins wording.
@MainActor struct OpenElsewhereTests {
	typealias Owner = SessionProcessStatus.Owner

	private func hosted() -> HostedSession {
		HostedSession(workingDirectory: URL(filePath: "/tmp"), title: "Hosted", resumedSessionId: "s1", history: TranscriptFold())
	}

	@Test func anotherAppPickedAsOwnerIsAlsoOpen() {
		let monitored = SessionProcessStatus(phase: .idle, owner: Owner(app: .terminal, pid: 10))
		#expect(hosted().processStatus(monitored: monitored).otherOwners.map(\.app) == [.terminal])
	}

	@Test func quadNodesOwnRecordIsNotAnotherApp() {
		var monitored = SessionProcessStatus(phase: .idle, owner: Owner(app: .quadNode, pid: 11))
		monitored.otherOwners = [Owner(app: .desktop, pid: 12), Owner(app: .quadNode, pid: 13)]
		#expect(hosted().processStatus(monitored: monitored).otherOwners.map(\.app) == [.desktop])
	}

	@Test func openAppsListsTheOwnerFirst() {
		var status = SessionProcessStatus(phase: .idle, owner: Owner(app: .desktop, pid: 1))
		status.otherOwners = [Owner(app: .terminal, pid: 2)]
		#expect(status.openApps == [.desktop, .terminal])
		#expect(SessionProcessStatus(phase: .inactive).openApps.isEmpty)
	}

	@Test func wording() {
		#expect(OpenElsewhereText.badge([.desktop, .terminal]) == "Open in 2 apps")
		#expect(OpenElsewhereText.hostedNote(others: [.terminal]) == "Also open in Terminal · your next message continues it here")
		#expect(OpenElsewhereText.continuedElsewhere(by: .desktop) == "Desktop app continued this session — Reload to catch up")
		#expect(OpenElsewhereText.continuedElsewhere(by: nil) == "Another app continued this session — Reload to catch up")
		#expect(OpenElsewhereText.explanation([.quadNode, .terminal]).hasPrefix("Open in QuadNode and Terminal. Whoever sends the next message continues"))
	}
}
