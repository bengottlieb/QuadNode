import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadLink
@testable import QuadUI

/// A Mac known only through a fresh iCloud snapshot shows its sessions running, and stops once that snapshot passes the
/// link's freshness limit, without anything new arriving.
@MainActor struct RemoteStatusExpiryTests {
	typealias F = RemoteFixtures

	@Test func cloudOnlyNodeStopsRunningOnceItsSnapshotIsTooOld() async throws {
		let link = NodeLink(nodeInfo: { NodeInfo(id: "here", name: "here", appVersion: "1.0") }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), cloudInterval: .milliseconds(200), cloudKeepAlive: .milliseconds(200))
		#expect(link.cloudFreshness == 0.4)
		link.state = .on(connectedNodes: 0)
		var node = F.node(sessions: [F.session("r", phase: .inFlight)], connected: false)
		node.source = .cloud
		link.remoteNodes = ["studio": node]
		let workspace = Workspace(store: DemoSessionStore(), nodeLink: link)
		workspace.checksGuard = false
		let watcher = Task { await workspace.watchRemoteNodes() }
		defer { watcher.cancel() }
		#expect(await F.eventually { workspace.filtered(SessionFilter(collection: .running)).map(\.id) == ["node:studio:r"] })
		#expect(workspace.session("node:studio:r")?.remote?.isConnected == false)
		#expect(await F.eventually { workspace.filtered(SessionFilter(collection: .running)).isEmpty })
		#expect(workspace.session("node:studio:r") != nil)
	}
}
