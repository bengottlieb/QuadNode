import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadLink
@testable import QuadUI

/// The workspace follows the link's remote nodes, and never hands other nodes' sessions back to it.
@MainActor struct RemoteSessionLinkTests {
	typealias F = RemoteFixtures

	private func link(_ id: String, transport: NodeSharingTests.CountingTransport = .init()) -> NodeLink {
		NodeLink(nodeInfo: { NodeInfo(id: id, name: id, appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), makeTransport: { _, _ in transport }, broadcastInterval: .milliseconds(20))
	}

	private func workspace(_ link: NodeLink, local: [SessionSummary]) -> Workspace {
		let workspace = Workspace(store: DemoSessionStore(), nodeLink: link)
		workspace.allSessions = local
		workspace.updateVisibleSessions()
		return workspace
	}

	/// Two Macs that each list the other's sessions publish only their own, so nothing echoes back and forth.
	@Test func otherNodesSessionsAreNotRepublished() async throws {
		let (linkA, linkB) = (link("a"), link("b"))
		linkA.start()
		linkB.start()
		#expect(await F.eventually { linkA.state.isOn && linkB.state.isOn })
		let a = workspace(linkA, local: [F.local("shared"), F.local("only-a")])
		let b = workspace(linkB, local: [F.local("shared"), F.local("only-b")])
		for _ in 0..<2 {
			let fromA = try #require(a.localNodeSnapshot())
			let fromB = try #require(b.localNodeSnapshot())
			a.replaceRemoteSessions(from: [RemoteNode(snapshot: fromB, receivedAt: .now, source: .nearby, isConnected: true)])
			b.replaceRemoteSessions(from: [RemoteNode(snapshot: fromA, receivedAt: .now, source: .nearby, isConnected: true)])
		}
		#expect(Set(try #require(a.localNodeSnapshot()).sessions.map(\.id)) == ["shared", "only-a"])
		#expect(Set(try #require(b.localNodeSnapshot()).sessions.map(\.id)) == ["shared", "only-b"])
		#expect(Set(a.sessions.map(\.id)) == ["shared", "only-a", "node:b:only-b"])
		await linkA.stop()
		await linkB.stop()
	}

	@Test func followsRemoteNodesConnectionsAndSharingOff() async throws {
		let link = link("here")
		link.state = .on(connectedNodes: 1)
		link.remoteNodes = ["studio": F.node(sessions: [F.session("r", phase: .inFlight)])]
		let workspace = workspace(link, local: [F.local("here")])
		let watcher = Task { await workspace.watchRemoteNodes() }
		defer { watcher.cancel() }
		#expect(await F.eventually { workspace.session("node:studio:r") != nil })

		workspace.toggleHidden(try #require(workspace.session("node:studio:r")))
		link.remoteNodes["studio"] = F.node(sessions: [F.session("r", phase: .inFlight), F.session("s")])
		#expect(await F.eventually { workspace.session("node:studio:s") != nil })
		#expect(workspace.session("node:studio:r")?.isHidden == true)
		#expect(workspace.filtered(SessionFilter(collection: .hidden)).map(\.id) == ["node:studio:r"])
		#expect(workspace.filtered(SessionFilter(collection: .running)).map(\.id) == ["node:studio:r"])

		// Disconnected and not heard from within the link's freshness limit.
		link.remoteNodes["studio"] = F.node(sessions: [F.session("r", phase: .inFlight), F.session("s")], connected: false, receivedAt: .now - link.cloudFreshness - 60)
		#expect(await F.eventually { workspace.filtered(SessionFilter(collection: .running)).isEmpty })
		#expect(workspace.session("node:studio:r")?.remote?.isConnected == false)

		link.state = .off
		#expect(await F.eventually { workspace.sessions.map(\.id) == ["here"] })
	}

	@Test func noLinkOrNoRemoteNodesChangesNothing() async {
		let workspace = Workspace(store: DemoSessionStore())
		await workspace.watchRemoteNodes()
		workspace.replaceRemoteSessions(from: [])
		#expect(workspace.sessions.isEmpty && workspace.localProjectsByIdentity.isEmpty)
	}
}
