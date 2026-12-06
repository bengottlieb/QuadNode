import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The owner's live state of followed sessions (docs/protocol.md §7): sent when a follow starts and on each change,
/// only to followers, and kept by the follower while it follows.
@MainActor struct NodeLinkLiveStateTests {
	@Test func sentWhenTheFollowStarts() async throws {
		let session = FakeControlledSession()
		session.controlApprovals = [FakeControlledSession.approval("r1")]
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session)
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key] != nil })
		let state = try #require(nodes.follower.liveStates[LinkedNodes.key])
		#expect(state.canControl)
		#expect(state.approvals.map(\.requestID) == ["r1"])
		#expect(nodes.liveStatesSent.count == 1)
		await nodes.stop()
	}

	@Test func sentAgainOnEachChangeOnly() async throws {
		let session = FakeControlledSession()
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session)
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.liveStatesSent.count == 1 })
		session.isTurnRunning = true
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.isTurnRunning == true })
		session.controlApprovals = [FakeControlledSession.approval("r1")]
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.approvals.count == 1 })
		#expect(nodes.liveStatesSent.count == 3)
		// Touching the session without changing its state, or writing transcript lines, sends nothing more.
		session.isTurnRunning = true
		session.isSending = true
		try nodes.write(1..<3)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 3 })
		try await Task.sleep(for: .milliseconds(100))
		#expect(nodes.liveStatesSent.count == 3)
		session.isProcessRunning = false
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.reason == .notRunning })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.approvals.isEmpty == true)
		await nodes.stop()
	}

	@Test func notSentToNodesThatDontFollow() async throws {
		let session = FakeControlledSession()
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session)
		try await nodes.connect()
		session.isTurnRunning = true
		session.controlApprovals = [FakeControlledSession.approval("r1")]
		try await Task.sleep(for: .milliseconds(100))
		#expect(nodes.liveStatesSent.isEmpty)
		#expect(nodes.follower.liveStates.isEmpty)
		await nodes.stop()
	}

	@Test func togglingTheSettingFlipsControllability() async throws {
		let session = FakeControlledSession()
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session, allowing: false)
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.reason == .controlOff })
		nodes.owner.allowsRemoteControl = true
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.canControl == true })
		nodes.owner.allowsRemoteControl = false
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.reason == .controlOff })
		#expect(nodes.liveStatesSent.count == 3)
		await nodes.stop()
	}

	@Test func sessionNotHostedSaysSo() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(nil)
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.reason == .notHosted })
		await nodes.stop()
	}

	@Test func leavingOrLosingTheOwnerClearsTheLiveState() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(FakeControlledSession())
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key] != nil })
		nodes.follower.sendCommand(.interrupt, to: LinkedNodes.key)
		nodes.follower.stopFollowing(LinkedNodes.key)
		#expect(nodes.follower.liveStates.isEmpty)
		#expect(nodes.follower.sentCommands.isEmpty)

		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key] != nil })
		nodes.followerTransports.last!.emit(.peerDisconnected(LinkSample.peer("owner-peer", state: .disconnected)))
		#expect(await LinkSample.eventually { nodes.follower.liveStates.isEmpty })
		await nodes.stop()
	}
}
