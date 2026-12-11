import Foundation
import Testing
@testable import QuadModels

/// Taking a session over to answer its question (docs/protocol.md §7): `takeOverPrompt`'s `answering` and the live
/// state's `questionTakeOver`, both optional, left out when nil, and ignored by nodes that predate them.
struct QuestionTakeOverWireTests {
	private let id = UUID()

	@Test func answeringRoundTripsAndIsLeftOutWhenNil() throws {
		let command = SessionCommand(id: id, senderNodeID: "f", ownerNodeID: "o", sessionID: "s1", sentAt: Date(timeIntervalSince1970: 1_800_000_000), kind: .takeOverPrompt(text: "My answer", answering: "toolu_q1"))
		#expect(try SessionCommand.decode(command.encoded()) == command)
		#expect(try #require(String(data: command.encoded(), encoding: .utf8)).contains(#""answering":"toolu_q1""#))
		let plain = SessionCommand(id: id, senderNodeID: "f", ownerNodeID: "o", sessionID: "s1", kind: .takeOverPrompt(text: "hi"))
		#expect(try !#require(String(data: plain.encoded(), encoding: .utf8)).contains("answering"))
	}

	@Test func anOddAnsweringReadsAsAPlainTakeOverPrompt() throws {
		let json = #"{"id":"\#(id.uuidString)","senderNodeID":"f","ownerNodeID":"o","sessionID":"s","sentAt":"2026-12-01T10:00:00Z","kind":"takeOverPrompt","text":"hi","answering":7}"#
		#expect(try SessionCommand.decode(Data(json.utf8)).kind == .takeOverPrompt(text: "hi"))
	}

	@Test func questionTakeOverRoundTripsAndIsLeftOutWhenNil() throws {
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted, takeOver: .blocked(reason: "Waiting for an answer in Desktop app"), questionTakeOver: "toolu_q1")
		#expect(try SessionLiveState.decode(state.encoded()) == state)
		#expect(try #require(String(data: state.encoded(), encoding: .utf8)).contains(#""questionTakeOver":"toolu_q1""#))
		let plain = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted, takeOver: .available)
		#expect(try !#require(String(data: plain.encoded(), encoding: .utf8)).contains("questionTakeOver"))
	}

	@Test func anOlderOrOddQuestionTakeOverReadsAsNil() throws {
		let older = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","reason":"notHosted","takeOver":{"status":"blocked","reason":"x"}}"#.utf8))
		#expect(older.questionTakeOver == nil)
		let odd = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","reason":"notHosted","questionTakeOver":{"id":1}}"#.utf8))
		#expect(odd.questionTakeOver == nil)
	}
}
