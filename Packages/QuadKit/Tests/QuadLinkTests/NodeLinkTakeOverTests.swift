import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The owner's rules for another node's `takeOverPrompt` for a session another app has open there (docs/protocol.md
/// §7), and the takeover in its live state.
@MainActor struct NodeLinkTakeOverTests {
	private func linked(_ fake: FakeTakeOver, hosting session: FakeControlledSession? = nil, allowing: Bool = true, following: Bool = true) async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session, allowing: allowing)
		nodes.offerTakeOver(fake)
		if following { try await nodes.followLive() } else { try await nodes.connect() }
		return nodes
	}

	@Test func availableTakeOverRunsWithTheTrimmedPrompt() async throws {
		let fake = FakeTakeOver()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "  Run the tests\n"))) == .done)
		#expect(fake.requests == [.init(sessionID: "s1", prompt: "Run the tests")])
		fake.outcome = .rejected(.takeOverRefused, detail: "Session is working in Terminal")
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "again"))) == .rejected(.takeOverRefused, detail: "Session is working in Terminal"))
		await nodes.stop()
	}

	@Test func commonRulesComeFirst() async throws {
		let fake = FakeTakeOver()
		let off = try await linked(fake, allowing: false)
		#expect(try await off.outcome(of: off.command(.takeOverPrompt(text: "hi"))) == .rejected(.controlOff))
		await off.stop()
		let notFollowing = try await linked(fake, following: false)
		#expect(try await notFollowing.outcome(of: notFollowing.command(.takeOverPrompt(text: "hi"))) == .rejected(.notFollowing))
		await notFollowing.stop()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi"), sentAt: .now.addingTimeInterval(-125))) == .rejected(.expired))
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: " \n"))) == .rejected(.emptyPrompt))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func blockedOrNotApplicableIsRejected() async throws {
		let fake = FakeTakeOver()
		fake.availability = .blocked(reason: "Session is working in Terminal")
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi"))) == .rejected(.takeOverRefused, detail: "Session is working in Terminal"))
		fake.availability = .blocked(reason: "")
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi"))) == .rejected(.takeOverRefused))
		fake.availability = nil
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi"))) == .rejected(.notHosted))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func hostedSessionTakesItAsAPlainPrompt() async throws {
		let fake = FakeTakeOver()
		let session = FakeControlledSession()
		let nodes = try await linked(fake, hosting: session)
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi"))) == .done)
		#expect(session.prompts == ["hi"])
		session.isProcessRunning = false
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "again"))) == .rejected(.notRunning))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func oneTakeOverAtATimeAndARepeatRunsOnce() async throws {
		let fake = FakeTakeOver()
		fake.isHeld = true
		let nodes = try await linked(fake)
		let first = nodes.command(.takeOverPrompt(text: "hi"))
		try nodes.deliver(first)
		#expect(await LinkSample.eventually { fake.requests.count == 1 })
		try nodes.deliver(first)
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "other"))) == .rejected(.busy))
		fake.release()
		#expect(await LinkSample.eventually { nodes.results.contains { $0.commandID == first.id } })
		#expect(nodes.results.filter { $0.commandID == first.id }.map(\.outcome) == [.done])
		#expect(fake.requests.count == 1)
		await nodes.stop()
	}

	/// What an owner that predates `takeOverPrompt` does with it: it reads as `.unknown` (`SessionTakeOverWireTests`); for
	/// a session not hosted there the hosting rule answers first (`notHosted`), for a hosted one `unknownCommand`.
	/// Nothing is taken over either way.
	@Test func anUnknownKindIsRejected() async throws {
		let fake = FakeTakeOver()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.unknown("moveToThisMac"))) == .rejected(.notHosted))
		nodes.host(FakeControlledSession())
		#expect(try await nodes.outcome(of: nodes.command(.unknown("moveToThisMac"))) == .rejected(.unknownCommand, detail: "moveToThisMac"))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func liveStateSaysWhetherItCanBeTakenOver() async throws {
		let fake = FakeTakeOver()
		let nodes = try await linked(fake)
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.takeOver == .available })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.reason == .notHosted)
		fake.availability = .blocked(reason: "Session is working in Terminal")
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.takeOver == .blocked(reason: "Session is working in Terminal") })
		nodes.owner.allowsRemoteControl = false
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.takeOver == nil })
		let session = FakeControlledSession()
		nodes.host(session)
		fake.availability = .available
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.canControl == true })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.takeOver == nil)
		await nodes.stop()
	}
}
