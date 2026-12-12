import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// A hosted session another app continued (docs/protocol.md §7): the owner says so in the live state while it can be
/// controlled, and runs another node's `reload` only then, one at a time, answering with the app's outcome.
@MainActor struct NodeLinkReloadTests {
	private func linked(_ fake: FakeReload, hosting session: FakeControlledSession? = FakeControlledSession()) async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session)
		nodes.offerReload(fake)
		try await nodes.followLive()
		return nodes
	}

	private func continued(_ nodes: LinkedNodes) -> SessionLiveState.ContinuedElsewhere? {
		nodes.follower.liveStates[LinkedNodes.key]?.continuedElsewhere
	}

	@Test func liveStateCarriesTheRefusalWhileControllable() async throws {
		let fake = FakeReload()
		let session = FakeControlledSession()
		let nodes = try await linked(fake, hosting: session)
		#expect(await LinkSample.eventually { continued(nodes) == .init(prompt: "Run the tests", app: "desktop") })
		session.isProcessRunning = false
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.reason == .notRunning })
		#expect(continued(nodes) == nil)
		session.isProcessRunning = true
		#expect(await LinkSample.eventually { continued(nodes) != nil })
		nodes.owner.allowsRemoteControl = false
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.reason == .controlOff })
		#expect(continued(nodes) == nil)
		nodes.owner.allowsRemoteControl = true
		fake.continued = nil
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.canControl == true })
		#expect(continued(nodes) == nil)
		await nodes.stop()
	}

	@Test func reloadRunsWhileBehind() async throws {
		let fake = FakeReload()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.reload)) == .done)
		#expect(fake.requests == ["s1"])
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.canControl == true && continued(nodes) == nil })
		fake.continued = .init(prompt: "")
		fake.outcome = .rejected(.reloadFailed, detail: "Session is working in Desktop app")
		#expect(try await nodes.outcome(of: nodes.command(.reload)) == .rejected(.reloadFailed, detail: "Session is working in Desktop app"))
		await nodes.stop()
	}

	@Test func nothingToCatchUpOrNotHostedIsRejected() async throws {
		let fake = FakeReload()
		fake.continued = nil
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.reload)) == .rejected(.upToDate))
		nodes.host(nil)
		fake.continued = .init(prompt: "hi")
		#expect(try await nodes.outcome(of: nodes.command(.reload)) == .rejected(.notHosted))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func oneReloadAtATime() async throws {
		let fake = FakeReload()
		fake.isHeld = true
		let nodes = try await linked(fake)
		let first = nodes.command(.reload)
		try nodes.deliver(first)
		#expect(await LinkSample.eventually { fake.requests.count == 1 })
		try nodes.deliver(first)
		#expect(try await nodes.outcome(of: nodes.command(.reload)) == .rejected(.busy))
		fake.release()
		#expect(await LinkSample.eventually { nodes.results.contains { $0.commandID == first.id } })
		#expect(nodes.results.filter { $0.commandID == first.id }.map(\.outcome) == [.done])
		#expect(fake.requests.count == 1)
		await nodes.stop()
	}
}
