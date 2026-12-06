import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The follower's side of control (docs/protocol.md §7): each command's status, and a whole approval end to end.
@MainActor struct NodeLinkCommandTests {
	private func status(_ id: UUID, in nodes: LinkedNodes) -> SentCommand.Status? {
		nodes.follower.sentCommands[id]?.status
	}

	@Test func commandGoesFromSendingToDone() async throws {
		let session = FakeControlledSession()
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session)
		try await nodes.followLive()
		let id = nodes.follower.sendCommand(.prompt(text: "hi"), to: LinkedNodes.key)
		#expect(status(id, in: nodes) == .sending)
		#expect(await LinkSample.eventually { status(id, in: nodes) == .done })
		#expect(session.prompts == ["hi"])
		await nodes.stop()
	}

	@Test func rejectionCarriesTheReason() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(FakeControlledSession(), allowing: false)
		try await nodes.followLive()
		let id = nodes.follower.sendCommand(.interrupt, to: LinkedNodes.key)
		#expect(await LinkSample.eventually { status(id, in: nodes) == .rejected(.controlOff, detail: nil) })
		await nodes.stop()
	}

	@Test func noAnswerAfterTheTimeout() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings(commandTimeout: .milliseconds(150)))
		nodes.host(FakeControlledSession())
		try await nodes.followLive()
		// The owner's answers get lost.
		nodes.ownerTransport.setRelay(nil)
		let id = nodes.follower.sendCommand(.prompt(text: "hi"), to: LinkedNodes.key)
		#expect(status(id, in: nodes) == .sending)
		#expect(await LinkSample.eventually { status(id, in: nodes) == .noAnswer })
		#expect(nodes.results.map(\.outcome) == [.done])
		await nodes.stop()
	}

	@Test func unroutableCommandFailsAtOnce() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.follower.start()
		#expect(await LinkSample.eventually { nodes.follower.state.isOn })
		let id = nodes.follower.sendCommand(.prompt(text: "hi"), to: LinkedNodes.key)
		#expect(status(id, in: nodes) == .unreachable)
		await nodes.stop()
	}

	@Test func approvalEndToEnd() async throws {
		let session = FakeControlledSession()
		session.isTurnRunning = true
		session.controlApprovals = [FakeControlledSession.approval("r1", command: "swift test")]
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session)
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.approvals.count == 1 })
		let approval = try #require(nodes.follower.liveStates[LinkedNodes.key]?.approvals.first)
		#expect(approval.request.input["command"]?.stringValue == "swift test")

		let id = nodes.follower.sendCommand(.decision(requestID: approval.requestID, decision: .allow(updatedInput: nil)), to: LinkedNodes.key)
		#expect(await LinkSample.eventually { status(id, in: nodes) == .done })
		#expect(session.controlApprovals.isEmpty)
		#expect(session.answers == [.init(requestID: "r1", decision: .allow(updatedInput: .object(["command": .string("swift test")])))])
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.approvals.isEmpty == true })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.isTurnRunning == true)
		await nodes.stop()
	}

	@Test func liveStateFitsANearbyFrame() throws {
		let huge = String(repeating: "abc/", count: 1_000_000)
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil, approvals: [FakeControlledSession.approval("r1", command: huge)])
		let data = try state.encodedForNearby()
		#expect(try Data(nearbyMessage: SessionLiveStateMessage(state: data)).count <= NodeSnapshotMessage.wireByteBudget)
		let decoded = try SessionLiveState.decode(data)
		#expect(decoded.approvals.first?.request.input["command"]?.stringValue?.contains("[truncated ") == true)
	}
}
