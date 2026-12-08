import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// Moving a session through iCloud (docs/protocol.md §9): steps as `move` records, bytes as `moveChunk` records
/// deleted once acked, and the iCloud cap.
@MainActor struct NodeLinkCloudMoveTests {
	private func linked(_ settings: FollowSettings = LinkedNodes.cloudMoveSettings()) async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: settings, hub: FakeCloudHub())
		try nodes.write(0..<1)
		try await nodes.connectThroughCloud()
		nodes.follower.startFollowing(LinkedNodes.key)
		guard await LinkSample.eventually({ nodes.followed?.status == .live && !nodes.owner.servedFollows.isEmpty }) else { throw LinkTimeout() }
		try nodes.writeBigLine(bytes: 3 << 20)
		try nodes.write(1..<3)
		return nodes
	}

	@Test func moveThroughCloudArrivesByteIdentical() async throws {
		let nodes = try await linked()
		let (owner, receiver) = nodes.offerMove()
		let moved = await nodes.move()
		#expect(moved?.status == .done)
		#expect(receiver.installed == nodes.transcriptBytes)
		#expect(await LinkedNodes.soon { owner.mark?.state == .moved && owner.unpublished == ["s1"] })
		#expect(owner.stops == ["s1"])
		#expect(nodes.ownerTransport.messages.contains { $0 is SessionMoveChunkMessage } == false)
		let chunks = nodes.ownerCloud?.hub?.saved.filter { $0.kind == .moveChunk } ?? []
		#expect(chunks.count > 6)
		#expect(chunks.allSatisfy { $0.fitsBudget && $0.name.hasPrefix("moveChunk.") })
		// Acked chunks go, and the move's records once it ended and they're old enough (not here: 30 s).
		#expect(await LinkedNodes.soon { nodes.records(from: "owner", .moveChunk).isEmpty })
		#expect(nodes.records(from: "owner", .move).count == 1 && nodes.records(from: "follower", .move).count == 1)
		await nodes.stop()
	}

	@Test func tooLargeForICloudIsRefused() async throws {
		var settings = LinkedNodes.cloudMoveSettings()
		settings.move.cloudCap = 1 << 20
		let nodes = try await linked(settings)
		let (owner, _) = nodes.offerMove()
		let id = await nodes.prepareMove()
		#expect(nodes.follower.incomingMoves[id]?.offer?.availability == .blocked(reason: SessionMoveText.tooLargeForICloud))
		nodes.follower.confirmMove(id)
		#expect(nodes.follower.incomingMoves[id]?.offer == nodes.follower.incomingMoves[id].flatMap { if case .offered(let offer) = $0.status { offer } else { nil } })
		// Asked to start anyway, the owner checks the cap after its snapshot and calls the move off.
		let start = SessionMove(moveID: UUID(), senderNodeID: "follower", recipientNodeID: "owner", sessionID: "s1", step: .start(existing: nil))
		let name = NodeCloudMessage.name(.move, from: "follower", to: "owner", move: start.moveID)
		nodes.ownerCloud?.emit(.messages([NodeCloudMessage(kind: .move, name: name, senderNodeID: "follower", recipientNodeID: "owner", sessionID: "s1", payload: try start.encoded())]))
		#expect(await LinkedNodes.soon { nodes.records(from: "owner", .move).contains { (try? SessionMove.decode($0.payload))?.step == .abort(reason: SessionMoveText.tooLargeForICloud) } })
		#expect(await LinkSample.eventually { owner.mark == nil && nodes.owner.outgoingMoves.isEmpty })
		#expect(nodes.records(from: "owner", .moveChunk).isEmpty)
		await nodes.stop()
	}
}
