import Foundation
import Testing
@testable import QuadModels

/// The takeover wire values (docs/protocol.md §7): a live state's `takeOver`, the `takeOverPrompt` command and the
/// `takeOverRefused` result, and how nodes that predate them read them.
struct SessionTakeOverWireTests {
	private let id = UUID()

	@Test func liveStateTakeOverRoundTrips() throws {
		let available = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted, takeOver: .available)
		#expect(try SessionLiveState.decode(available.encoded()) == available)
		let blocked = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted, takeOver: .blocked(reason: "Session is working in Terminal"))
		#expect(try SessionLiveState.decode(blocked.encoded()) == blocked)
		let json = try #require(String(data: available.encoded(), encoding: .utf8))
		#expect(json.contains(#""takeOver":{"status":"available"}"#))
	}

	@Test func liveStateWithoutTakeOverIsNotApplicable() throws {
		let older = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","canControl":false,"reason":"notHosted","isTurnRunning":false,"approvals":[]}"#.utf8))
		#expect(older.reason == .notHosted)
		#expect(older.takeOver == nil)
		let plain = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil)
		#expect(try !#require(String(data: plain.encoded(), encoding: .utf8)).contains("takeOver"))
	}

	@Test func unknownTakeOverStatusReadsAsNotApplicable() throws {
		let newer = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","reason":"notHosted","takeOver":{"status":"moveAvailable"}}"#.utf8))
		#expect(newer.takeOver == nil)
		let odd = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","reason":"notHosted","takeOver":"yes"}"#.utf8))
		#expect(odd.takeOver == nil)
		let bare = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","reason":"notHosted","takeOver":{"status":"blocked","more":1}}"#.utf8))
		#expect(bare.takeOver == .blocked(reason: ""))
	}

	@Test func takeOverPromptRoundTrips() throws {
		let command = SessionCommand(id: id, senderNodeID: "f", ownerNodeID: "o", sessionID: "s1", sentAt: Date(timeIntervalSince1970: 1_800_000_000), kind: .takeOverPrompt(text: "Run the tests"))
		#expect(try SessionCommand.decode(command.encoded()) == command)
		let json = try #require(String(data: command.encoded(), encoding: .utf8))
		#expect(json.contains(#""kind":"takeOverPrompt""#))
		#expect(json.contains(#""text":"Run the tests""#))
	}

	/// An owner that predates `takeOverPrompt` knows only `prompt`, `decision` and `interrupt`; anything else reads as
	/// `.unknown(name)`, which it rejects as `unknownCommand` (`NodeLinkTakeOverTests`).
	@Test func olderOwnerReadsTakeOverPromptAsUnknown() throws {
		let json = #"{"id":"\#(id.uuidString)","senderNodeID":"f","ownerNodeID":"o","sessionID":"s","sentAt":"2026-12-01T10:00:00Z","kind":"takeOverPrompt","text":"hi"}"#
		struct OlderKinds: Decodable {
			let kind: String
			var isKnown: Bool { ["prompt", "decision", "interrupt"].contains(kind) }
		}
		#expect(try !JSONDecoder().decode(OlderKinds.self, from: Data(json.utf8)).isKnown)
		#expect(try SessionCommand.decode(Data(json.utf8)).kind == .takeOverPrompt(text: "hi"))
		let untexted = try SessionCommand.decode(Data(json.replacingOccurrences(of: #","text":"hi""#, with: "").utf8))
		#expect(untexted.kind == .takeOverPrompt(text: ""))
	}

	@Test func promptlessTakeOverRoundTrips() throws {
		let command = SessionCommand(id: id, senderNodeID: "f", ownerNodeID: "o", sessionID: "s1", sentAt: Date(timeIntervalSince1970: 1_800_000_000), kind: .takeOver)
		#expect(try SessionCommand.decode(command.encoded()) == command)
		let json = try #require(String(data: command.encoded(), encoding: .utf8))
		#expect(json.contains(#""kind":"takeOver""#))
		#expect(!json.contains("text"))
		#expect(!json.contains("answering"))
	}

	/// An owner that predates `takeOver` (with `takeOverPrompt`) reads it as `.unknown("takeOver")` and rejects it
	/// (`NodeLinkPromptlessTakeOverTests`); stray fields don't change what this version reads.
	@Test func olderOwnerReadsTakeOverAsUnknown() throws {
		let json = #"{"id":"\#(id.uuidString)","senderNodeID":"f","ownerNodeID":"o","sessionID":"s","sentAt":"2026-12-01T10:00:00Z","kind":"takeOver","text":"ignored"}"#
		struct OlderKinds: Decodable {
			let kind: String
			var isKnown: Bool { ["prompt", "decision", "interrupt", "takeOverPrompt"].contains(kind) }
		}
		#expect(try !JSONDecoder().decode(OlderKinds.self, from: Data(json.utf8)).isKnown)
		#expect(try SessionCommand.decode(Data(json.utf8)).kind == .takeOver)
	}

	@Test func takeOverRefusedResultRoundTrips() throws {
		let refused = SessionCommandResult(commandID: id, sessionID: "s", outcome: .rejected(.takeOverRefused, detail: "Session is working in Terminal"))
		#expect(try SessionCommandResult.decode(refused.encoded()) == refused)
		let json = try #require(String(data: refused.encoded(), encoding: .utf8))
		#expect(json.contains(#""reason":"takeOverRefused""#))
	}
}
