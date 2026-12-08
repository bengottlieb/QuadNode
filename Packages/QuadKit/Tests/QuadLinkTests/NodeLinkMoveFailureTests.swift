import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// A move's steps repeated, a pending lease running out, and the transcript growing before `received`
/// (docs/protocol.md §9).
@MainActor struct NodeLinkMoveFailureTests {
	private func linked(_ settings: FollowSettings = LinkedNodes.moveSettings()) async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: settings)
		try await nodes.followLive()
		try nodes.writeBigLine(bytes: 1 << 20)
		return nodes
	}

	@Test func repeatedStepsRunOnce() async throws {
		let nodes = try await linked()
		let (owner, receiver) = nodes.offerMove()
		// Every move step, either way, arrives twice.
		let ownerSide = nodes.ownerTransport
		let followerSide = nodes.followerTransports.last!
		ownerSide.setRelay { message in
			let peer = LinkSample.peer("owner-peer")
			followerSide.emit(.messageReceived(message, from: peer))
			if message is SessionMoveMessage { followerSide.emit(.messageReceived(message, from: peer)) }
		}
		followerSide.setRelay { message in
			let peer = LinkSample.peer("follower-peer")
			ownerSide.emit(.messageReceived(message, from: peer))
			if message is SessionMoveMessage { ownerSide.emit(.messageReceived(message, from: peer)) }
		}
		#expect(await nodes.move()?.status == .done)
		#expect(await LinkSample.eventually { owner.mark?.state == .moved })
		try await Task.sleep(for: .milliseconds(200))
		#expect(receiver.installed == nodes.transcriptBytes)
		#expect(receiver.installs == 1 && receiver.resumes == 1)
		#expect(owner.marks(.committed) == 1 && owner.marks(.moved) == 1)
		#expect(owner.stops == ["s1"] && owner.unpublished == ["s1"])
		#expect(owner.mark?.state == .moved)
		await nodes.stop()
	}

	@Test func anExpiredLeaseClearsTheMark() async throws {
		var settings = LinkedNodes.moveSettings()
		settings.move.lease = .milliseconds(300)
		let nodes = try await linked(settings)
		let (owner, _) = nodes.offerMove()
		// The follower never asked, so it ignores the chunks and never acks.
		try nodes.deliverMove(.start(existing: nil), id: UUID())
		#expect(await LinkSample.eventually { owner.mark?.state == .pending })
		#expect(nodes.owner.outgoingMoves["s1"] != nil)
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.move == .blocked(reason: SessionMoveText.busy) })
		#expect(await LinkSample.eventually { owner.mark == nil && nodes.owner.outgoingMoves.isEmpty })
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.move == .available })
		nodes.owner.allowsRemoteControl = false
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.move == nil })
		#expect(nodes.ownerSteps.contains(.abort(reason: SessionMoveText.leaseExpired)))
		#expect(owner.stops.isEmpty && owner.marks(.committed) == 0)
		#expect(nodes.owner.control.takingOver.isEmpty)
		await nodes.stop()
	}

	@Test func aTranscriptThatGrewIsNotMoved() async throws {
		let nodes = try await linked()
		let (owner, receiver) = nodes.offerMove()
		owner.growsAfterSnapshot = true
		let moved = await nodes.move()
		#expect(moved?.status == .failed(reason: SessionMoveText.changed))
		#expect(await LinkSample.eventually { owner.mark == nil })
		#expect(owner.marks(.committed) == 0 && owner.stops.isEmpty && owner.unpublished.isEmpty)
		#expect(receiver.installs == 0)
		#expect(nodes.owner.outgoingMoves.isEmpty)
		await nodes.stop()
	}

	@Test func aStalledMoveIsCalledOffByTheReceiver() async throws {
		var settings = LinkedNodes.moveSettings()
		settings.move.stallTimeout = .seconds(1)
		let nodes = try await linked(settings)
		let (owner, receiver) = nodes.offerMove()
		// Every chunk is lost: the receiver gives up and tells the owner, which clears its mark.
		let followerSide = nodes.followerTransports.last!
		nodes.ownerTransport.setRelay { message in
			guard !(message is SessionMoveChunkMessage) else { return }
			followerSide.emit(.messageReceived(message, from: LinkSample.peer("owner-peer")))
		}
		#expect(await nodes.move()?.status == .failed(reason: SessionMoveText.stalled))
		#expect(await LinkSample.eventually { owner.mark == nil && nodes.owner.outgoingMoves.isEmpty })
		#expect(owner.marks(.pending) >= 1 && owner.stops.isEmpty)
		#expect(receiver.installs == 0)
		await nodes.stop()
	}
}
