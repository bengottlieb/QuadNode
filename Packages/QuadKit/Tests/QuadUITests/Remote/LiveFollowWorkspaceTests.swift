import Foundation
import QuadLink
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// Follow Live Sessions on a workspace listing another Mac's sessions: the selection moves as their statuses change,
/// but never away from a session whose composer holds unsent text (it would be lost).
@MainActor struct LiveFollowWorkspaceTests {
	typealias F = RemoteFixtures

	@Test func holdsOffWhileTheShownSessionHasUnsentText() throws {
		let workspace = F.workspace(local: [], nodes: [F.node(sessions: [F.session("a"), F.session("b", phase: .inFlight)])])
		workspace.select(try #require(workspace.session("node:studio:a")))
		#expect(workspace.liveSessionToFollow()?.id == "node:studio:b")
		let key = TranscriptFollowKey(nodeID: "studio", sessionID: "a")
		workspace.noteDraft(isEmpty: false, for: key)
		#expect(workspace.liveSessionToFollow() == nil)
		workspace.noteDraft(isEmpty: true, for: key)
		#expect(workspace.liveSessionToFollow()?.id == "node:studio:b")
	}

	@Test func theSelectionMovesWhenTheShownSessionEnds() async throws {
		let workspace = F.workspace(local: [], nodes: [F.node(sessions: [F.session("a", phase: .inFlight), F.session("b")])])
		workspace.select(try #require(workspace.session("node:studio:b")))
		let following = Task { await workspace.followLiveSessions() }
		defer { following.cancel() }
		#expect(await F.eventually { workspace.selection == .session("node:studio:a") })

		// "a" ends while "c" starts: switch. Then "c" ends with nothing else live: stay.
		workspace.replaceRemoteSessions(from: [F.node(sessions: [F.session("a"), F.session("b"), F.session("c", phase: .inFlight)])])
		#expect(await F.eventually { workspace.selection == .session("node:studio:c") })
		workspace.replaceRemoteSessions(from: [F.node(sessions: [F.session("a"), F.session("b"), F.session("c")])])
		try await Task.sleep(for: .milliseconds(100))
		#expect(workspace.selection == .session("node:studio:c"))
	}
}
