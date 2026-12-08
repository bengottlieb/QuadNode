import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

/// Following a transcript end to end between two links over fake transports (docs/protocol.md §6).
@MainActor struct NodeLinkFollowTests {
	private func settings(lifetime: TimeInterval = 30, backfillBytes: Int = 4 << 20) -> FollowSettings {
		var settings = FollowSettings()
		settings.heartbeat = .seconds(60)
		settings.lifetime = lifetime
		settings.poll = .milliseconds(20)
		settings.backfillBytes = backfillBytes
		return settings
	}

	@Test func followBackfillsAppendsAcksAndStops() async throws {
		let nodes = try LinkedNodes(settings: settings())
		try nodes.write(0..<5)
		try await nodes.connect()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 5 })
		#expect(nodes.follower.followedTranscripts[LinkedNodes.key]?.status == .live)
		#expect(nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.firstLine == 0)
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))

		try nodes.write(5..<7)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 7 })
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))
		// The follower's marker after each chunk is the ack.
		#expect(await LinkSample.eventually { nodes.owner.servedFollows[LinkedNodes.served]?.acknowledged == 7 })

		nodes.follower.stopFollowing(LinkedNodes.key)
		#expect(nodes.follower.followedTranscripts.isEmpty)
		#expect(await LinkSample.eventually { nodes.owner.servedFollows.isEmpty })
		let sent = nodes.chunksSent.count
		try nodes.write(7..<9)
		try await Task.sleep(for: .milliseconds(200))
		#expect(nodes.chunksSent.count == sent)
		await nodes.stop()
	}

	@Test func firstFollowLoadsOnlyRecentHistory() async throws {
		let nodes = try LinkedNodes(settings: settings(backfillBytes: 45))
		try nodes.write(0..<50)
		try await nodes.connect()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 50 })
		let state = try #require(nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror)
		#expect(state.firstLine == 45)
		#expect(String(decoding: nodes.mirrored(), as: UTF8.self) == (45..<50).map { #"{"n":\#($0)}"# + "\n" }.joined())
		await nodes.stop()
	}

	@Test func followExpiresWithoutMarkers() async throws {
		// Markers carry whole-second timestamps, so the effective lifetime here is 1–2 s.
		let nodes = try LinkedNodes(settings: settings(lifetime: 2))
		try nodes.write(0..<3)
		try await nodes.connect()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.status == .live })
		// The owner served it (checked in what it sent: the served follow itself may already have run out its 1–2 s
		// lifetime by the time a poll runs, with the whole package keeping the main actor busy).
		#expect(!nodes.chunksSent.isEmpty)
		// No heartbeat comes within the lifetime, so the owner drops the follow by itself.
		for _ in 0..<50 where !nodes.owner.servedFollows.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
		#expect(nodes.owner.servedFollows.isEmpty)
		let sent = nodes.chunksSent.count
		try nodes.write(3..<5)
		try await Task.sleep(for: .milliseconds(200))
		#expect(nodes.chunksSent.count == sent)
		#expect(nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 3)
		await nodes.stop()
	}

	@Test func sessionNotSharedIsRefused() async throws {
		let nodes = try LinkedNodes(settings: settings())
		try await nodes.connect()
		let hidden = TranscriptFollowKey(nodeID: "owner", sessionID: "hidden")
		nodes.follower.startFollowing(hidden)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[hidden]?.status == .unavailable })
		#expect(nodes.owner.servedFollows.isEmpty)
		#expect(nodes.chunksSent.isEmpty)
		await nodes.stop()
	}

	@Test func lostChunkIsResentAfterTheNextMarker() async throws {
		let nodes = try LinkedNodes(settings: settings())
		try nodes.write(0..<5)
		try await nodes.connect()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 5 })
		nodes.dropChunks.drop(next: 1)
		let sent = nodes.chunksSent.count
		try nodes.write(5..<6)
		#expect(await LinkSample.eventually { nodes.chunksSent.count == sent + 1 })
		// The next chunk leaves a gap: the follower drops it and sends its real cursor, and the owner starts over there.
		try nodes.write(6..<7)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 7 })
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))
		await nodes.stop()
	}

	@Test func unreachableOwnerLeavesTheFollowWaiting() async throws {
		let nodes = try LinkedNodes(settings: settings())
		try nodes.write(0..<2)
		nodes.follower.start()
		#expect(await LinkSample.eventually { nodes.follower.state.isOn })
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(nodes.follower.followedTranscripts[LinkedNodes.key]?.status == .unreachable)
		await nodes.stop()
	}
}
