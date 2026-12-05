import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// Another node's copy of one of this Mac's own sessions (a second instance on this Mac) is left out: the transcript is
/// on this disk, so the local row is the truth.
@MainActor struct RemoteOwnSessionTests {
	typealias F = RemoteFixtures

	@Test func remoteCopyOfALocalSessionIsNotListed() {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: [F.session("here"), F.session("there")])])
		#expect(workspace.sessions.map(\.id).sorted() == ["here", "node:studio:there"])
		#expect(workspace.board().sessions(.paused).filter(\.isRemote).map(\.id) == ["node:studio:there"])
	}

	@Test func nodeWithOnlyLocalCopiesLeavesNoRemoteProject() {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: [F.session("here")])])
		#expect(workspace.sessions.map(\.id) == ["here"])
		#expect(!workspace.sessionTree().projects.contains { $0.key.rootPath.hasPrefix(ProjectKey.remotePrefix) })
	}

	@Test func preferenceListsOwnSessionsFromOtherNodes() {
		let workspace = F.workspace(local: [F.local("here")], nodes: [])
		workspace.showsOwnSessionsFromOtherNodes = true
		workspace.replaceRemoteSessions(from: [F.node(sessions: [F.session("here"), F.session("there")])])
		#expect(workspace.sessions.map(\.id).sorted() == ["here", "node:studio:here", "node:studio:there"])
	}
}
