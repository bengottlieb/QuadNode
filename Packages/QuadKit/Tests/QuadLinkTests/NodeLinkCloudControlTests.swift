import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// Control and record hygiene through iCloud (docs/protocol.md §8): commands as records, answers coming back, records
/// for other nodes left alone, and budgets.
@MainActor struct NodeLinkCloudControlTests {
	private func followLiveThroughCloud(_ nodes: LinkedNodes) async throws {
		try nodes.write(0..<1)
		try await nodes.connectThroughCloud()
		nodes.follower.startFollowing(LinkedNodes.key)
		guard await LinkSample.eventually({ nodes.followed?.status == .live && !nodes.owner.servedFollows.isEmpty }) else { throw LinkTimeout() }
	}

	@Test func commandThroughCloudRunsAndItsResultReturns() async throws {
		let session = FakeControlledSession()
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		nodes.host(session)
		try await followLiveThroughCloud(nodes)
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.canControl == true })
		let id = nodes.follower.sendCommand(.prompt(text: "hi"), to: LinkedNodes.key)
		#expect(nodes.follower.sentCommands[id]?.status == .sending)
		#expect(await LinkSample.eventually { nodes.follower.sentCommands[id]?.status == .done })
		#expect(session.prompts == ["hi"])
		// Answered: the command record goes, and then its result.
		#expect(await LinkSample.eventually { nodes.records(from: "follower", .command).isEmpty && nodes.records(from: "owner", .commandResult).isEmpty })
		await nodes.stop()
	}

	@Test func commandThroughCloudIsRejectedWhileControlIsOff() async throws {
		let session = FakeControlledSession()
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		nodes.host(session, allowing: false)
		try await followLiveThroughCloud(nodes)
		let id = nodes.follower.sendCommand(.prompt(text: "hi"), to: LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.follower.sentCommands[id]?.status == .rejected(.controlOff, detail: nil) })
		#expect(session.prompts.isEmpty)
		await nodes.stop()
	}

	@Test func tooLongCommandIsNeverWritten() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		nodes.host(FakeControlledSession())
		try await followLiveThroughCloud(nodes)
		let id = nodes.follower.sendCommand(.prompt(text: String(repeating: "x", count: NodeCloudMessage.requestByteBudget)), to: LinkedNodes.key)
		#expect(nodes.follower.sentCommands[id]?.status == .rejected(.tooLong, detail: nil))
		try await Task.sleep(for: .milliseconds(100))
		#expect(nodes.ownerCloud?.hub?.saved.contains { $0.kind == .command } == false)
		await nodes.stop()
	}

	@Test func oversizedRequestRecordsCantBeWritten() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		try await nodes.connectThroughCloud()
		let big = NodeCloudMessage(kind: .feedHead, name: "feedHead.big", senderNodeID: "owner", recipientNodeID: "follower", sessionID: "s1", payload: Data(count: NodeCloudMessage.requestByteBudget + 1))
		#expect(!big.fitsBudget)
		#expect(!nodes.owner.cloudSave(big))
		var fits = big
		fits.payload = Data(count: NodeCloudMessage.requestByteBudget)
		#expect(nodes.owner.cloudSave(fits))
		#expect(await LinkSample.eventually { nodes.records(from: "owner").map(\.payload.count) == [NodeCloudMessage.requestByteBudget] })
		await nodes.stop()
	}

	@Test func recordsAddressedToAnotherNodeAreIgnored() async throws {
		let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
		try nodes.write(0..<2)
		try await nodes.connectThroughCloud()
		func marker(to owner: String) throws -> NodeCloudMessage {
			let follow = TranscriptFollow(followerNodeID: "follower", ownerNodeID: owner, sessionID: "s1", cursor: nil)
			return NodeCloudMessage(kind: .follow, name: NodeCloudMessage.name(.follow, from: "follower", to: owner, session: "s1"), senderNodeID: "follower", recipientNodeID: owner, sessionID: "s1", payload: try follow.encoded())
		}
		nodes.ownerCloud?.emit(.messages([try marker(to: "elsewhere")]))
		try await Task.sleep(for: .milliseconds(100))
		#expect(nodes.owner.servedFollows.isEmpty)

		let other = TranscriptFollowKey(nodeID: "owner", sessionID: "s2")
		nodes.follower.startFollowing(other)
		let chunk = try TranscriptChunk(ownerNodeID: "owner", sessionID: "s2", startLine: 0, firstLine: 0, lines: [Data("{}".utf8)]).encoded()
		nodes.followerCloud?.emit(.messages([NodeCloudMessage(kind: .chunk, name: "chunk.x", senderNodeID: "owner", recipientNodeID: "someone-else", sessionID: "s2", payload: chunk)]))
		try await Task.sleep(for: .milliseconds(100))
		#expect(nodes.follower.followedTranscripts[other]?.mirror == nil)
		nodes.followerCloud?.emit(.messages([NodeCloudMessage(kind: .chunk, name: "chunk.y", senderNodeID: "owner", recipientNodeID: "follower", sessionID: "s2", payload: chunk)]))
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[other]?.mirror?.nextLine == 1 })

		// The same marker addressed to the owner is served.
		nodes.ownerCloud?.emit(.messages([try marker(to: "owner")]))
		#expect(await LinkSample.eventually { nodes.owner.servedFollows[LinkedNodes.served]?.isCloud == true })
		await nodes.stop()
	}
}
