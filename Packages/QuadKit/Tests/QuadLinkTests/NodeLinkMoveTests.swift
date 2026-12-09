import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// Moving a session to another node over the local network (docs/protocol.md §9): the whole handshake, a
/// receiver that already has a prefix, and a reclaim (the same protocol the other way).
@MainActor struct NodeLinkMoveTests {
	private func linked() async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: LinkedNodes.moveSettings())
		try await nodes.followLive()
		try nodes.writeBigLine(bytes: 3 << 20)
		try nodes.write(1..<3)
		return nodes
	}

	@Test func moveArrivesByteIdentical() async throws {
		let nodes = try await linked()
		let (owner, receiver) = nodes.offerMove()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.move == .available })
		let moved = await nodes.move()
		#expect(moved?.status == .done)
		#expect(moved?.offer?.size == UInt64(nodes.transcriptBytes.count))
		#expect(receiver.installed == nodes.transcriptBytes)
		#expect(receiver.installs == 1 && receiver.resumes == 1)
		#expect(await LinkSample.eventually { owner.mark?.state == .moved })
		#expect(owner.marks.map(\.state).first == .pending)
		#expect(owner.mark?.state == .moved && owner.mark?.targetNodeID == "follower" && owner.mark?.snapshotSize == UInt64(nodes.transcriptBytes.count))
		#expect(owner.stops == ["s1"] && owner.unpublished == ["s1"])
		#expect(nodes.owner.outgoingMoves.isEmpty)
		#expect(nodes.moveChunksSent.count > 12)
		#expect(nodes.owner.control.takingOver.isEmpty)
		await nodes.stop()
	}

	@Test func onlyTheBytesAfterAnExactPrefixMove() async throws {
		let nodes = try await linked()
		let prefix = nodes.transcriptBytes
		try nodes.write(3..<6)
		let (owner, receiver) = nodes.offerMove(existing: prefix)
		#expect(await nodes.move()?.status == .done)
		#expect(receiver.installed == nodes.transcriptBytes)
		#expect(nodes.moveChunksSent.map(\.offset) == [UInt64(prefix.count)])
		#expect(await LinkSample.eventually { owner.mark?.state == .moved })
		await nodes.stop()
	}

	@Test func aDifferentCopyIsRefused() async throws {
		let nodes = try await linked()
		var other = nodes.transcriptBytes
		other[0] = UInt8(ascii: "[")
		let (owner, _) = nodes.offerMove(existing: other.prefix(10))
		let id = await nodes.prepareMove()
		#expect(nodes.follower.incomingMoves[id]?.offer?.availability == .blocked(reason: SessionMoveText.differentCopy))
		nodes.follower.confirmMove(id)
		#expect(nodes.follower.incomingMoves[id]?.status == .offered(nodes.follower.incomingMoves[id]!.offer!))
		// An owner asked to start anyway checks the prefix itself, after marking, and calls it off.
		try nodes.deliverMove(.start(existing: SessionMoveCopy(size: 10, sha256: sha256Hex(other.prefix(10)))), id: UUID())
		#expect(await LinkSample.eventually { nodes.ownerSteps.contains(.abort(reason: SessionMoveText.differentCopy)) })
		#expect(await LinkSample.eventually { owner.mark == nil && nodes.owner.outgoingMoves.isEmpty })
		#expect(owner.marks(.pending) == 1)
		#expect(nodes.moveChunksSent.isEmpty)
		await nodes.stop()
	}

	@Test func leftoverPartsAreRemovedOnceAtStart() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.moveSettings())
		let (_, receiver) = nodes.offerMove()
		try await nodes.connect()
		#expect(await LinkSample.eventually { receiver.leftoversRemoved == 1 })
		await nodes.follower.restart()
		try await Task.sleep(for: .milliseconds(50))
		#expect(receiver.leftoversRemoved == 1)
		await nodes.stop()
	}

	/// Reclaim: the follower holds the session now (it moved there and grew), and the owner, which still has the old
	/// copy, moves it back; only the new bytes travel.
	@Test func reclaimRunsTheSameProtocolTheOtherWay() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.moveSettings(), ownerMirror: true)
		try nodes.write(0..<3)
		let old = nodes.transcriptBytes
		let current = nodes.root.appending(path: "b.jsonl")
		try (old + Data(#"{"n":3}"#.utf8 + [10])).write(to: current)
		let holder = FakeMoveOwner(transcript: current)
		nodes.follower.transcriptLocator = { $0.sessionID == "s1" ? current : nil }
		nodes.follower.moveOwner = holder
		nodes.follower.allowsRemoteControl = true
		let reclaimer = FakeMoveReceiver(folder: nodes.root.appending(path: "OwnerMoves"), existing: old)
		nodes.owner.moveReceiver = reclaimer
		try await nodes.connect()
		nodes.follower.publish(LinkSample.snapshot(node: "follower", sessions: ["s1"]))
		#expect(await LinkSample.eventually { nodes.owner.remoteNodes["follower"]?.isConnected == true })
		let key = TranscriptFollowKey(nodeID: "follower", sessionID: "s1")
		nodes.owner.startFollowing(key)
		#expect(await LinkSample.eventually { !nodes.follower.servedFollows.isEmpty })
		let id = nodes.owner.prepareMove(key)
		#expect(await LinkedNodes.soon { nodes.owner.incomingMoves[id]?.offer != nil })
		nodes.owner.confirmMove(id)
		#expect(await LinkedNodes.soon { nodes.owner.incomingMoves[id]?.isFinished == true })
		#expect(nodes.owner.incomingMoves[id]?.status == .done)
		#expect(reclaimer.installed == (try Data(contentsOf: current)))
		#expect(await LinkSample.eventually { holder.mark?.state == .moved && holder.mark?.targetNodeID == "owner" })
		#expect(holder.unpublished == ["s1"])
		await nodes.stop()
	}
}
