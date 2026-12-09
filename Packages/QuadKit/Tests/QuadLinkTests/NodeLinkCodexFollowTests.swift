import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadLink

#if os(macOS)
	/// Following a Codex session's feed file (docs/protocol.md §6): served only to a marker that declares the format, over
	/// Nearby and iCloud alike, its lines (later ones replacing earlier items) landing in the follower's mirror.
	@MainActor struct NodeLinkCodexFollowTests {
		private func settings() -> FollowSettings {
			var settings = FollowSettings()
			settings.heartbeat = .seconds(60)
			settings.lifetime = 30
			settings.poll = .milliseconds(20)
			return settings
		}

		private func entry(_ item: String, _ text: String) -> JSONValue {
			CodexTranscriptLine.entry(item: .object(["type": .string("agentMessage"), "id": .string(item), "text": .string(text)]), turnID: "t1", startedAtMs: 1_000, completedAtMs: nil)
		}

		/// The owner serves `s1` from a Codex feed file, and only to markers that read the format.
		private func serveFeed(_ nodes: LinkedNodes) throws -> CodexFeedFile {
			let feed = try CodexFeedFile(url: nodes.root.appending(path: "codex-feed.jsonl"))
			let url = feed.url
			nodes.owner.transcriptLocator = { follow in follow.sessionID == "s1" && follow.formats.contains(TranscriptFollow.codexFormat) ? url : nil }
			return feed
		}

		private func mirroredKinds(_ nodes: LinkedNodes) -> [TranscriptItem.Kind] {
			CodexTranscriptLine.items(fromLines: nodes.mirrored().split(separator: 0x0a).map { Data($0) }).map(\.kind)
		}

		@Test func feedLinesReachTheMirror() async throws {
			let nodes = try LinkedNodes(settings: settings())
			var feed = try serveFeed(nodes)
			try feed.append([entry("a", "Working")])
			try await nodes.connect()
			nodes.follower.startFollowing(LinkedNodes.key)
			#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 1 })
			#expect(nodes.follower.followedTranscripts[LinkedNodes.key]?.status == .live)

			try feed.append([entry("a", "Done"), entry("b", "Next")])
			#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 3 })
			#expect(nodes.mirrored() == (try Data(contentsOf: feed.url)))
			#expect(mirroredKinds(nodes) == [.assistantText("Done"), .assistantText("Next")])
			await nodes.stop()
		}

		/// An older follower's marker names no formats: it's refused, as before.
		@Test func markerWithoutTheFormatIsRefused() async throws {
			let nodes = try LinkedNodes(settings: settings())
			var feed = try serveFeed(nodes)
			try feed.append([entry("a", "Working")])
			try await nodes.connect()
			nodes.owner.receive(TranscriptFollow(followerNodeID: "follower", ownerNodeID: "owner", sessionID: "s1", cursor: nil), via: .nearby(LinkSample.peer("follower-peer")))
			#expect(await LinkSample.eventually { nodes.ownerTransport.messages.contains { $0 is TranscriptUnavailableMessage } })
			#expect(nodes.owner.servedFollows.isEmpty)
			#expect(nodes.chunksSent.isEmpty)
			await nodes.stop()
		}

		@Test func feedFollowsThroughCloud() async throws {
			let nodes = try LinkedNodes(settings: LinkedNodes.cloudSettings(), hub: FakeCloudHub())
			var feed = try serveFeed(nodes)
			try feed.append([entry("a", "Working")])
			try await nodes.connectThroughCloud()
			nodes.follower.startFollowing(LinkedNodes.key)
			#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 1 })
			#expect(nodes.followed?.isThroughICloud == true)
			#expect(nodes.records(from: "follower", .follow).contains { (try? TranscriptFollow.decode($0.payload))?.formats == TranscriptFollow.readableFormats })

			try feed.append([entry("a", "Done")])
			#expect(await LinkSample.eventually { nodes.followed?.mirror?.nextLine == 2 })
			#expect(mirroredKinds(nodes) == [.assistantText("Done")])
			await nodes.stop()
		}
	}
#endif
