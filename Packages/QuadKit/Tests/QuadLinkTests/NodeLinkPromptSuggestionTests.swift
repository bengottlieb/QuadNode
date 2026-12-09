import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// A hosted session's suggested next prompt reaches a follower in the live state (docs/protocol.md §7) only while
/// the follower could send it: control allowed and no turn running.
@MainActor struct NodeLinkPromptSuggestionTests {
	@Test func followsTheHostedSessionsSuggestion() async throws {
		let session = FakeControlledSession()
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session)
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key] != nil })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.promptSuggestion == nil)

		session.promptSuggestion = "push it"
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.promptSuggestion == "push it" })

		// A turn running makes it stale; the session clears it once the next prompt is sent.
		session.isTurnRunning = true
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.isTurnRunning == true })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.promptSuggestion == nil)
		await nodes.stop()
	}

	@Test func notSentWhileControlIsOff() async throws {
		let session = FakeControlledSession()
		session.promptSuggestion = "push it"
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session, allowing: false)
		try await nodes.followLive()
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.reason == .controlOff })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.promptSuggestion == nil)
		await nodes.stop()
	}
}
