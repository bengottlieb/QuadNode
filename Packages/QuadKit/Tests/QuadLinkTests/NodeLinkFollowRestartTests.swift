import Foundation
import Testing
@testable import QuadLink

/// The iOS app stops its link in the background (iOS kills its sockets) and starts it again on coming back. A transcript
/// left open meanwhile must pick up where its mirror stopped once the link is back, without being reopened.
@MainActor struct NodeLinkFollowRestartTests {
	@Test func openFollowCatchesUpAfterTheFollowerRestarts() async throws {
		var settings = FollowSettings()
		settings.heartbeat = .seconds(60)
		settings.poll = .milliseconds(20)
		let nodes = try LinkedNodes(settings: settings)
		try nodes.write(0..<3)
		try await nodes.connect()
		nodes.follower.startFollowing(LinkedNodes.key)
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 3 })

		await nodes.follower.stop()
		#expect(nodes.follower.followedTranscripts[LinkedNodes.key]?.status == .unreachable)
		// Turns sent from elsewhere while the app was away.
		try nodes.write(3..<6)

		// A fresh transport, as after coming back to the front; the heartbeat is a minute off, so only the reconnect resends the follow.
		try await nodes.connect()
		#expect(await LinkSample.eventually { nodes.follower.followedTranscripts[LinkedNodes.key]?.mirror?.nextLine == 6 })
		#expect(nodes.follower.followedTranscripts[LinkedNodes.key]?.status == .live)
		#expect(nodes.mirrored() == (try Data(contentsOf: nodes.transcript)))
		await nodes.stop()
	}
}
