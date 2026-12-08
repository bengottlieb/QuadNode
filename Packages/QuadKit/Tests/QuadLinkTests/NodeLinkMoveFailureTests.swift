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

	/// The pending mark and the busy live state only last for the lease, so they're checked in what the owner recorded
	/// and sent, not polled: with the whole package running, the main actor can be busy for longer than a short lease.
	/// The lease is long enough for the owner's live state watch to send the busy state while the move is pending.
	@Test func anExpiredLeaseClearsTheMark() async throws {
		var settings = LinkedNodes.moveSettings()
		settings.move.lease = .seconds(2)
		let nodes = try await linked(settings)
		let (owner, _) = nodes.offerMove()
		// The follower never asked, so it ignores the chunks and never acks.
		try nodes.deliverMove(.start(existing: nil), id: UUID())
		#expect(await LinkedNodes.soon { owner.marks(.pending) >= 1 })
		// Busy comes from the outgoing move (`moveEligibility`), so it shows the move was under way.
		#expect(await LinkedNodes.soon { nodes.liveStatesSent.contains { $0.move == .blocked(reason: SessionMoveText.busy) } })
		#expect(await LinkedNodes.soon { owner.mark == nil && nodes.owner.outgoingMoves.isEmpty })
		#expect(await LinkedNodes.soon { nodes.follower.liveStates[LinkedNodes.key]?.move == .available })
		nodes.owner.allowsRemoteControl = false
		#expect(await LinkedNodes.soon { nodes.follower.liveStates[LinkedNodes.key]?.move == nil })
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

	/// The stall runs from the receiver's confirm on the real clock, so it has to outlast the owner getting the move
	/// under way (its pending mark) even while the rest of the package keeps the main actor busy.
	@Test func aStalledMoveIsCalledOffByTheReceiver() async throws {
		var settings = LinkedNodes.moveSettings()
		settings.move.stallTimeout = .seconds(3)
		let nodes = try await linked(settings)
		let (owner, receiver) = nodes.offerMove()
		// Every chunk is lost: the receiver gives up and tells the owner, which clears its mark.
		let followerSide = nodes.followerTransports.last!
		nodes.ownerTransport.setRelay { message in
			guard !(message is SessionMoveChunkMessage) else { return }
			followerSide.emit(.messageReceived(message, from: LinkSample.peer("owner-peer")))
		}
		#expect(await nodes.move()?.status == .failed(reason: SessionMoveText.stalled))
		#expect(await LinkedNodes.soon { owner.mark == nil && nodes.owner.outgoingMoves.isEmpty })
		#expect(owner.marks(.pending) >= 1, "the owner had started the move")
		#expect(owner.stops.isEmpty)
		#expect(receiver.installs == 0)
		await nodes.stop()
	}
}
