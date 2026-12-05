import Foundation
import Nearby
import QuadLink
import QuadModels
import QuadSessions
import Synchronization
import Testing
@testable import QuadUI

/// The workspace's side of sharing: which snapshot it builds and hands to the link.
@MainActor struct NodeSharingTests {
	/// Counts what the link sends; one peer is connected as soon as the link starts.
	final class CountingTransport: NodeLinkTransport {
		let sent = Mutex<[NodeSnapshot]>([])
		let continuation = Mutex<AsyncStream<NearbyEvent>.Continuation?>(nil)

		func events() -> AsyncStream<NearbyEvent> {
			AsyncStream { continuation in self.continuation.withLock { $0 = continuation } }
		}

		func start() async throws {
			_ = continuation.withLock { $0 }?.yield(.peerConnected(NearbyPeer(id: .init(rawValue: "peer"), displayName: "Peer", state: .connected)))
		}

		func stop() async {}

		func send<Message: NearbyMessage>(_ message: Message, to peer: NearbyPeer) async throws {
			guard let message = message as? NodeSnapshotMessage, let snapshot = try? NodeSnapshot.decode(message.snapshot) else { return }
			sent.withLock { $0.append(snapshot) }
		}
	}

	let transport = CountingTransport()
	let node = NodeInfo(id: "here", name: "Here", appVersion: "1.0")

	private func link() -> NodeLink {
		NodeLink(nodeInfo: { [node] in node }, keys: FixedNodeLinkKey(Data(repeating: 1, count: 32)), makeTransport: { [transport] _, _ in transport }, broadcastInterval: .milliseconds(20))
	}

	private func workspace(link: NodeLink?) -> Workspace {
		let workspace = Workspace(store: DemoSessionStore(), nodeLink: link)
		workspace.allSessions = [session("a", minutes: 1), session("b", minutes: 2)]
		workspace.updateVisibleSessions()
		return workspace
	}

	private func session(_ id: String, minutes: Double) -> SessionSummary {
		SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), cwd: "/tmp/\(id)", modified: .now.addingTimeInterval(-minutes * 60))
	}

	private func eventually(_ condition: () -> Bool) async -> Bool {
		for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
		return condition()
	}

	@Test func sharingOffBuildsNothing() async {
		#expect(workspace(link: nil).localNodeSnapshot() == nil)
		let link = link()
		let workspace = workspace(link: link)
		#expect(workspace.localNodeSnapshot() == nil)
		workspace.publishNodeSnapshot()
		link.start()
		#expect(await eventually { link.state.isOn })
		#expect(workspace.localNodeSnapshot()?.sessions.map(\.id) == ["a", "b"])
		await link.stop()
		#expect(workspace.localNodeSnapshot() == nil)
		#expect(transport.sent.withLock { $0.isEmpty })
	}

	@Test func hiddenSessionsAreNotPublished() async {
		let link = link()
		link.start()
		#expect(await eventually { link.state == .on(connectedNodes: 1) })
		let workspace = workspace(link: link)
		workspace.toggleHidden(workspace.sessions[1])
		#expect(workspace.localNodeSnapshot()?.sessions.map(\.id) == ["a"])
		workspace.publishNodeSnapshot()
		#expect(await eventually { transport.sent.withLock { $0.count } == 1 })
		#expect(transport.sent.withLock { $0[0].sessions.map(\.id) } == ["a"])
		await link.stop()
	}

	@Test func statusChangePublishesANewSnapshot() async {
		let link = link()
		link.start()
		#expect(await eventually { link.state == .on(connectedNodes: 1) })
		let workspace = workspace(link: link)
		workspace.publishNodeSnapshot()
		#expect(await eventually { transport.sent.withLock { $0.count } == 1 })
		#expect(transport.sent.withLock { $0[0].sessions[0].phase } == "inactive")
		workspace.publishNodeSnapshot()
		workspace.processStatuses = ["a": SessionProcessStatus(phase: .inFlight)]
		workspace.publishNodeSnapshot()
		#expect(await eventually { transport.sent.withLock { $0.count } == 2 })
		#expect(transport.sent.withLock { $0[1].sessions[0].phase } == "inFlight")
		#expect(transport.sent.withLock { $0[1].node } == node)
		await link.stop()
	}
}
