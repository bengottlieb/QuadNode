import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The owner's rules for running another node's command (docs/protocol.md §7), one rule per test.
@MainActor struct NodeLinkControlTests {
	private func linked(hosting session: FakeControlledSession?, allowing: Bool = true, following: Bool = true) async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(session, allowing: allowing)
		if following { try await nodes.followLive() } else { try await nodes.connect() }
		return nodes
	}

	@Test func controlOffIsRejected() async throws {
		let session = FakeControlledSession()
		let nodes = try await linked(hosting: session, allowing: false)
		#expect(try await nodes.outcome(of: nodes.command(.prompt(text: "hi"))) == .rejected(.controlOff))
		#expect(session.prompts.isEmpty)
		await nodes.stop()
	}

	@Test func senderNotFollowingIsRejected() async throws {
		let session = FakeControlledSession()
		let nodes = try await linked(hosting: session, following: false)
		#expect(try await nodes.outcome(of: nodes.command(.prompt(text: "hi"))) == .rejected(.notFollowing))
		#expect(session.prompts.isEmpty)
		await nodes.stop()
	}

	@Test func commandOlderThanTwoMinutesIsRejected() async throws {
		let session = FakeControlledSession()
		let nodes = try await linked(hosting: session)
		#expect(try await nodes.outcome(of: nodes.command(.prompt(text: "hi"), sentAt: .now.addingTimeInterval(-125))) == .rejected(.expired))
		#expect(session.prompts.isEmpty)
		await nodes.stop()
	}

	@Test func repeatedCommandRunsOnceAndGetsTheSameResult() async throws {
		let session = FakeControlledSession()
		let nodes = try await linked(hosting: session)
		let command = nodes.command(.prompt(text: "hi"))
		#expect(try await nodes.outcome(of: command) == .done)
		#expect(try await nodes.outcome(of: command) == .done)
		#expect(nodes.results.filter { $0.commandID == command.id }.count == 2)
		#expect(session.prompts == ["hi"])
		await nodes.stop()
	}

	@Test func sessionNotHostedOrEndedIsRejected() async throws {
		let nodes = try await linked(hosting: nil)
		#expect(try await nodes.outcome(of: nodes.command(.interrupt)) == .rejected(.notHosted))
		let ended = FakeControlledSession()
		ended.isProcessRunning = false
		ended.isTurnRunning = true
		nodes.host(ended)
		#expect(try await nodes.outcome(of: nodes.command(.interrupt)) == .rejected(.notRunning))
		#expect(ended.interrupts == 0)
		await nodes.stop()
	}

	@Test func promptIsTrimmedAndSentUnlessEmptyOrBusy() async throws {
		let session = FakeControlledSession()
		let nodes = try await linked(hosting: session)
		#expect(try await nodes.outcome(of: nodes.command(.prompt(text: "  Run the tests\n"))) == .done)
		#expect(session.prompts == ["Run the tests"])
		#expect(try await nodes.outcome(of: nodes.command(.prompt(text: " \n"))) == .rejected(.emptyPrompt))
		session.isSending = true
		#expect(try await nodes.outcome(of: nodes.command(.prompt(text: "again"))) == .rejected(.busy))
		#expect(session.prompts == ["Run the tests"])
		await nodes.stop()
	}

	@Test func decisionForTheFirstApprovalResolvesItWithTheOwnersInput() async throws {
		let session = FakeControlledSession()
		session.controlApprovals = [FakeControlledSession.approval("r1", command: "make test"), FakeControlledSession.approval("r2")]
		let nodes = try await linked(hosting: session)
		#expect(try await nodes.outcome(of: nodes.command(.decision(requestID: "r1", decision: .allow(updatedInput: nil)))) == .done)
		#expect(session.answers == [.init(requestID: "r1", decision: .allow(updatedInput: .object(["command": .string("make test")])))])
		#expect(session.controlApprovals.map(\.requestID) == ["r2"])
		#expect(try await nodes.outcome(of: nodes.command(.decision(requestID: "r2", decision: .deny(message: "")))) == .done)
		#expect(session.answers.last == .init(requestID: "r2", decision: .deny(message: "The user denied this tool call.")))
		await nodes.stop()
	}

	@Test func decisionForAnotherOrUnknownRequestIsRejected() async throws {
		let session = FakeControlledSession()
		session.controlApprovals = [FakeControlledSession.approval("r1"), FakeControlledSession.approval("r2")]
		let nodes = try await linked(hosting: session)
		#expect(try await nodes.outcome(of: nodes.command(.decision(requestID: "r2", decision: .allow(updatedInput: nil)))) == .rejected(.notWaiting))
		#expect(try await nodes.outcome(of: nodes.command(.decision(requestID: "gone", decision: .deny(message: "no")))) == .rejected(.notWaiting))
		#expect(session.answers.isEmpty)
		#expect(session.controlApprovals.count == 2)
		await nodes.stop()
	}

	@Test func persistingDecisionIsRejected() async throws {
		let session = FakeControlledSession()
		session.controlApprovals = [FakeControlledSession.approval("r1")]
		let nodes = try await linked(hosting: session)
		let always = PermissionDecision.allow(updatedInput: nil, updatedPermissions: [.object(["type": .string("addRules")])])
		#expect(try await nodes.outcome(of: nodes.command(.decision(requestID: "r1", decision: always))) == .rejected(.notAllowed))
		#expect(session.answers.isEmpty)
		#expect(session.controlApprovals.count == 1)
		await nodes.stop()
	}

	@Test func interruptNeedsARunningTurn() async throws {
		let session = FakeControlledSession()
		let nodes = try await linked(hosting: session)
		#expect(try await nodes.outcome(of: nodes.command(.interrupt)) == .rejected(.noTurn))
		#expect(session.interrupts == 0)
		session.isTurnRunning = true
		#expect(try await nodes.outcome(of: nodes.command(.interrupt)) == .done)
		#expect(session.interrupts == 1)
		#expect(try await nodes.outcome(of: nodes.command(.unknown("takeOver"))) == .rejected(.unknownCommand, detail: "takeOver"))
		await nodes.stop()
	}
}
