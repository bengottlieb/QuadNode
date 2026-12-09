import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// Other Macs' sessions in the listing: live status while their Mac is connected, never working or needing you while it
/// isn't, dropped after a day; their work animates the Dock, but its needs-you badge is this Mac's own.
@MainActor struct RemoteSessionListingTests {
	typealias F = RemoteFixtures

	private let phases: [NodeSession] = [F.session("wait", phase: .waitingForYou), F.session("work", phase: .inFlight), F.session("bg", phase: .backgroundWork), F.session("idle", phase: .idle), F.session("off")]

	private func ids(_ sessions: [SessionSummary]) -> Set<String> { Set(sessions.map(\.id)) }

	@Test func connectedNodeCountsInNeedsYouRunningBoardAndAttention() throws {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: phases)])
		#expect(workspace.sessions.count == 6)
		#expect(ids(workspace.filtered(SessionFilter(collection: .needsYou))) == ["node:studio:wait"])
		#expect(ids(workspace.filtered(SessionFilter(collection: .running))) == ["node:studio:work", "node:studio:bg"])
		let board = workspace.board()
		#expect(ids(board.sessions(.needsYou)) == ["node:studio:wait"])
		#expect(ids(board.sessions(.running)) == ["node:studio:work", "node:studio:bg"])
		#expect(workspace.attention(of: workspace.sessions) == .needsYou(1))
		let waiting = try #require(workspace.session("node:studio:wait"))
		#expect(workspace.status(for: waiting).waitingReason == "permission prompt")
		// Working on another Mac animates this Mac's Dock tile; waiting there doesn't badge it.
		#expect(workspace.dockConstellation == DockConstellation(isWorking: true, badge: nil))
		#expect(workspace.dockConstellation(includingOtherMacs: false) == .idle)
	}

	@Test func dockStaysStillForOtherMacsWithNothingWorking() {
		let waiting = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: [F.session("wait", phase: .waitingForYou), F.session("idle", phase: .idle)])])
		#expect(waiting.dockConstellation == .idle)
		let disconnected = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: phases, connected: false, receivedAt: .now - 3600)])
		#expect(disconnected.dockConstellation == .idle)
	}

	@Test func disconnectedNodeIsNeverWorkingOrNeedingYou() throws {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: phases, connected: false, receivedAt: .now - 3600)])
		#expect(workspace.sessions.count == 6)
		#expect(workspace.filtered(SessionFilter(collection: .needsYou)).isEmpty)
		#expect(workspace.filtered(SessionFilter(collection: .running)).isEmpty)
		#expect(workspace.board().sessions(.needsYou).isEmpty && workspace.board().sessions(.running).isEmpty)
		#expect(workspace.board().sessions(.paused).filter(\.isRemote).count == 5)
		#expect(workspace.attention(of: workspace.sessions) == SessionAttention.none)
		#expect(workspace.sessions.filter(\.isRemote).allSatisfy { workspace.status(for: $0).phase == .inactive })
	}

	@Test func needsYouReasonIsTheQuestionThatMacPublished() throws {
		var asking = F.session("ask", phase: .waitingForYou)
		asking.pendingAsk = "Ship it?\nOr wait"
		let workspace = F.workspace(local: [], nodes: [F.node(sessions: [asking, F.session("wait", phase: .waitingForYou)])])
		#expect(workspace.attentionReason(for: try #require(workspace.session("node:studio:ask"))) == "Ship it? Or wait")
		#expect(workspace.attentionReason(for: try #require(workspace.session("node:studio:wait"))) == nil)
	}

	@Test func nodeNotSeenForADayIsDropped() {
		let old = F.node("old", sessions: [F.session("a")], connected: false, receivedAt: .now - RemoteSession.nodeRetention - 60)
		let recent = F.node("recent", sessions: [F.session("b")], connected: false, receivedAt: .now - 3_600)
		let workspace = F.workspace(local: [], nodes: [old, recent])
		#expect(workspace.sessions.map(\.id) == ["node:recent:b"])
	}

	@Test func activeSearchTagsAndHiddenTreatRemoteSessionsLikeLocalOnes() throws {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: [F.session("r")])])
		let remote = try #require(workspace.session("node:studio:r"))
		#expect(ids(workspace.filtered(SessionFilter(collection: .active))) == ["here", remote.id])
		#expect(ids(workspace.filtered(SessionFilter(searchText: "them/App"))) == [remote.id])
		workspace.metadata.setTags(["x"], for: remote.id)
		workspace.metadata.togglePin(remote.id)
		#expect(ids(workspace.filtered(SessionFilter(tags: ["x"]))) == [remote.id])
		#expect(workspace.sessionTree().pinned.map(\.id) == [remote.id])
		workspace.toggleHidden(remote)
		#expect(ids(workspace.filtered(SessionFilter(collection: .hidden))) == [remote.id])
		#expect(ids(workspace.filtered(SessionFilter(collection: .active))) == ["here"])
	}

	@Test func aRememberedRemoteSessionIsNotRestored() throws {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: [F.session("r")])])
		#expect(SelectionMemory.restored(stored: "node:studio:r", current: nil, sessions: workspace.sessions) == nil)
		#expect(SelectionMemory.restored(stored: "here", current: nil, sessions: workspace.sessions) == .session("here"))
	}
}
