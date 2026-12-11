import Foundation
import QuadModels
import Testing
@testable import QuadLink

/// The one exception to the owner's takeover rules (docs/protocol.md §7): a `takeOverPrompt` answering the
/// AskUserQuestion the app there waits on runs although a plain takeover is blocked; the live state names that question.
@MainActor struct NodeLinkQuestionTakeOverTests {
	private func linked(_ fake: FakeTakeOver) async throws -> LinkedNodes {
		let nodes = try LinkedNodes(settings: LinkedNodes.controlSettings())
		nodes.host(nil, allowing: true)
		nodes.offerTakeOver(fake)
		try await nodes.followLive()
		return nodes
	}

	static func waitingOnQuestion() -> FakeTakeOver {
		let fake = FakeTakeOver()
		fake.availability = .blocked(reason: "Waiting for an answer in Desktop app")
		fake.question = "toolu_q1"
		return fake
	}

	@Test func anAnswerToThePendingQuestionIsRun() async throws {
		let fake = Self.waitingOnQuestion()
		let nodes = try await linked(fake)
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "My answer to your question:\n\"Which store?\"=\"SQLite\"", answering: "toolu_q1"))) == .done)
		#expect(fake.requests == [.init(sessionID: "s1", prompt: "My answer to your question:\n\"Which store?\"=\"SQLite\"", answering: "toolu_q1")])
		await nodes.stop()
	}

	@Test func aStaleOrMissingQuestionIsRefusedAsBefore() async throws {
		let fake = Self.waitingOnQuestion()
		let nodes = try await linked(fake)
		let refused = SessionCommandResult.Outcome.rejected(.takeOverRefused, detail: "Waiting for an answer in Desktop app")
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi", answering: "toolu_old"))) == refused)
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi"))) == refused)
		fake.question = nil
		#expect(try await nodes.outcome(of: nodes.command(.takeOverPrompt(text: "hi", answering: "toolu_q1"))) == refused)
		#expect(fake.requests.isEmpty)
		await nodes.stop()
	}

	@Test func liveStateNamesTheQuestionOnlyWhileAPlainTakeOverIsBlocked() async throws {
		let fake = Self.waitingOnQuestion()
		let nodes = try await linked(fake)
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.questionTakeOver == "toolu_q1" })
		fake.availability = .available
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.takeOver == .available })
		#expect(nodes.follower.liveStates[LinkedNodes.key]?.questionTakeOver == nil)
		fake.availability = .blocked(reason: "Waiting for an answer in Desktop app")
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.questionTakeOver == "toolu_q1" })
		nodes.owner.allowsRemoteControl = false
		#expect(await LinkSample.eventually { nodes.follower.liveStates[LinkedNodes.key]?.questionTakeOver == nil })
		await nodes.stop()
	}
}
