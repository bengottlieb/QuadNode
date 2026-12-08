import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// A session this Mac gave up: the local-hides-remote rule reversed while the Mac it went to lists it.
@MainActor struct WorkspaceMoveListingTests {
	private let remoteID = RemoteSession.listingID(nodeID: "studio", sessionID: "s1")

	@Test func theMacItMovedToReplacesTheLocalRow() {
		let workspace = RemoteFixtures.workspace(local: [RemoteFixtures.local("s1")], nodes: [RemoteFixtures.node("studio", sessions: [RemoteFixtures.session("s1")])])
		#expect(workspace.session("s1") != nil)
		#expect(workspace.session(remoteID) == nil)
		workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "studio", nodeName: "Studio", state: .pending), for: "s1")
		#expect(workspace.session("s1") != nil && workspace.session(remoteID) == nil)
		workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "studio", nodeName: "Studio", state: .moved), for: "s1")
		#expect(workspace.session("s1") == nil)
		#expect(workspace.session(remoteID) != nil)
		workspace.setMovedAway(nil, for: "s1")
		#expect(workspace.session("s1") != nil && workspace.session(remoteID) == nil)
	}

	@Test func theLocalRowStaysWhereThatMacDoesNotListIt() {
		let workspace = RemoteFixtures.workspace(local: [RemoteFixtures.local("s1")], nodes: [RemoteFixtures.node("studio", sessions: [RemoteFixtures.session("s1")])])
		workspace.setMovedAway(MovedAway(moveID: UUID(), nodeID: "laptop", nodeName: "Laptop", state: .moved), for: "s1")
		#expect(workspace.session("s1") != nil)
		#expect(workspace.session(remoteID) == nil)
		#expect(workspace.givenUp(workspace.session("s1")!)?.displayName == "Laptop")
	}

	@Test func aMovedRefusalIsNotContinuedElsewhere() {
		let moved = BlockedPrompt(text: "hi", reason: SessionGuard.movedReason(to: "Studio"))
		#expect(moved.isMoved && !moved.isContinuedElsewhere)
		#expect(BlockedPrompt(text: "hi", reason: SessionGuard.blockReason).isContinuedElsewhere)
	}

	@Test func aSessionMovedHereContinuesInItsNewFolder() {
		let metadata = SessionMetadataStore()
		metadata.setMovedIn(SessionMetadata.MovedIn(fromNodeID: "studio", fromNodeName: "Studio", workingDirectory: "/Users/me/App"), for: "s1")
		let workspace = Workspace(store: DemoSessionStore(), metadata: metadata)
		workspace.allSessions = [RemoteFixtures.local("s1", cwd: "/Users/them/App")]
		workspace.updateVisibleSessions()
		#expect(workspace.session("s1")?.cwd == "/Users/me/App")
	}
}
