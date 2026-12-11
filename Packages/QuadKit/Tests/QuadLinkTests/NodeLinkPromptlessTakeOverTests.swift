import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The owner's rules for another node's prompt-less `takeOver` (docs/protocol.md §7): exactly `takeOverPrompt`'s, without
/// a prompt and without the question exception.
@MainActor struct NodeLinkPromptlessTakeOverTests {
	private func linked(_ fake: FakeTakeOver, hosting session: FakeControlledSession? = nil, allowing: Bool = true) async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session, allowing: allowing)
		nodes.offerTakeOver(fake)
		try await nodes.followLive()
		return nodes
	}

	@Test func availableTakeOverRunsWithoutAPrompt() async throws {
		let fake = FakeTakeOver()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .done)
		#expect(fake.requests == [.init(sessionID: "s1", prompt: nil)])
		fake.outcome = .rejected(.takeOverRefused, detail: "The session is no longer listed.")
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .rejected(.takeOverRefused, detail: "The session is no longer listed."))
		await nodes.stop()
	}

	@Test func controlOffAndExpiryComeFirst() async throws {
		let fake = FakeTakeOver()
		let off = try await linked(fake, allowing: false)
		#expect(try await off.outcome(of: off.command(.takeOver)) == .rejected(.controlOff))
		await off.stop()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOver, sentAt: .now.addingTimeInterval(-125))) == .rejected(.expired))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func blockedOrNotApplicableIsRejected() async throws {
		let fake = FakeTakeOver()
		fake.availability = .blocked(reason: "Guard not installed")
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .rejected(.takeOverRefused, detail: "Guard not installed"))
		fake.availability = .blocked(reason: "Session is working in Terminal")
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .rejected(.takeOverRefused, detail: "Session is working in Terminal"))
		fake.availability = nil
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .rejected(.notHosted))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	/// The question exception is for an answer only: with the app waiting on a question, a prompt-less takeover is refused.
	@Test func theQuestionExceptionDoesNotApply() async throws {
		let fake = NodeLinkQuestionTakeOverTests.waitingOnQuestion()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .rejected(.takeOverRefused, detail: "Waiting for an answer in Desktop app"))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func oneTakeOverAtATimeWhicheverKind() async throws {
		let fake = FakeTakeOver()
		fake.isHeld = true
		let nodes = try await linked(fake)
		let first = nodes.command(.takeOver)
		try nodes.deliver(first)
		#expect(await LinkSample.eventually { fake.requests.count == 1 })
		try nodes.deliver(first)
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .rejected(.busy))
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi"))) == .rejected(.busy))
		fake.release()
		#expect(await LinkSample.eventually { nodes.results.contains { $0.commandID == first.id } })
		#expect(nodes.results.filter { $0.commandID == first.id }.map(\.outcome) == [.done])
		#expect(fake.requests.count == 1)
		await nodes.stop()
	}

	/// Already hosted (a race with another takeover, or a local Continue in QuadNode): nothing to do, so done.
	@Test func aHostedSessionIsAlreadyTakenOver() async throws {
		let fake = FakeTakeOver()
		let session = FakeControlledSession()
		let nodes = try await linked(fake, hosting: session)
		#expect(try await nodes.outcome(of: nodes.command(.takeOver)) == .done)
		#expect(session.prompts.isEmpty)
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	/// What an owner that predates `takeOver` does with it: it reads `.unknown("takeOver")` (`SessionTakeOverWireTests`),
	/// and for a session it doesn't host the hosting rule answers first, `notHosted`; nothing is taken over. (Here
	/// "takeOver" itself is known, so another unknown name stands in for it.)
	@Test func anOlderOwnerAnswersNotHosted() async throws {
		let fake = FakeTakeOver()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.unknown("takeOverNext"))) == .rejected(.notHosted))
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}
}
