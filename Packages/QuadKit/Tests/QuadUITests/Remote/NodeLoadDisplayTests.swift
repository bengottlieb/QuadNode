import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// A Mac's load as one short line, and carried from its snapshot to its listed sessions.
struct NodeLoadDisplayTests {
	let now = Date(timeIntervalSince1970: 1_800_000_000)
	let load = NodeLoad(cpuPercent: 40, availableMemoryBytes: 9 << 30, totalMemoryBytes: 32 << 30)

	@Test func statusText() {
		#expect(load.statusText() == "CPU 40 % · 9 GB free")
	}

	@Test func listedRemoteSessionsCarryTheNodesLoad() {
		let session = NodeSession(id: "s1", rawID: "s1", provider: "claude", modified: now, project: "scratch", phase: "idle")
		let snapshot = NodeSnapshot(node: NodeInfo(id: "studio", name: "Studio", appVersion: "1.0"), generatedAt: now, projects: [], sessions: [session], load: load)
		let summaries = RemoteSession.summaries(from: [RemoteNode(snapshot: snapshot, receivedAt: now, source: .cloud, isConnected: false)], now: now)
		#expect(summaries.map { $0.remote?.load } == [load])
	}
}
