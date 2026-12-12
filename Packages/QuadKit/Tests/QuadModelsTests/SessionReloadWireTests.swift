import Foundation
import Testing
@testable import QuadModels

/// Catching up a hosted session another app continued (docs/protocol.md §7): a live state's `continuedElsewhere`, the
/// `reload` command and its result reasons, and how nodes that predate them read them.
struct SessionReloadWireTests {
	private let id = UUID()

	@Test func liveStateContinuedElsewhereRoundTrips() throws {
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil, continuedElsewhere: .init(prompt: "Run the tests", app: "desktop"))
		#expect(try SessionLiveState.decode(state.encoded()) == state)
		let json = try #require(String(data: state.encoded(), encoding: .utf8))
		#expect(json.contains(#""continuedElsewhere":{"app":"desktop","prompt":"Run the tests"}"#))
		let anonymous = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil, continuedElsewhere: .init(prompt: ""))
		#expect(try SessionLiveState.decode(anonymous.encoded()) == anonymous)
		#expect(try !#require(String(data: anonymous.encoded(), encoding: .utf8)).contains(#""app""#))
	}

	@Test func missingOrUnreadableReadsAsUpToDate() throws {
		let older = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","canControl":true,"isTurnRunning":false,"approvals":[]}"#.utf8))
		#expect(older.canControl)
		#expect(older.continuedElsewhere == nil)
		#expect(try !#require(String(data: older.encoded(), encoding: .utf8)).contains("continuedElsewhere"))
		let odd = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","canControl":true,"continuedElsewhere":"yes"}"#.utf8))
		#expect(odd.continuedElsewhere == nil)
		let bare = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","canControl":true,"continuedElsewhere":{"app":3,"more":1}}"#.utf8))
		#expect(bare.continuedElsewhere == .init(prompt: ""))
	}

	/// Fitting the state into a frame drops a refused prompt that long rather than cutting it: a cut one sent again would
	/// be a different prompt.
	@Test func truncatingDropsALongRefusedPrompt() {
		let long = String(repeating: "x", count: 100)
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil, continuedElsewhere: .init(prompt: long, app: "terminal"))
		#expect(state.truncatingStrings(longerThan: 50).continuedElsewhere == .init(prompt: "", app: "terminal"))
		#expect(state.truncatingStrings(longerThan: 100).continuedElsewhere == state.continuedElsewhere)
	}

	@Test func reloadRoundTrips() throws {
		let command = SessionCommand(id: id, senderNodeID: "f", ownerNodeID: "o", sessionID: "s1", sentAt: Date(timeIntervalSince1970: 1_800_000_000), kind: .reload)
		#expect(try SessionCommand.decode(command.encoded()) == command)
		let json = try #require(String(data: command.encoded(), encoding: .utf8))
		#expect(json.contains(#""kind":"reload""#))
		#expect(!json.contains("text"))
	}

	/// An owner that predates `reload` reads it as `.unknown("reload")` and rejects it (`unknownCommand`); a follower only
	/// sends it after a live state said `continuedElsewhere`, which such an owner never sends.
	@Test func olderOwnerReadsReloadAsUnknown() throws {
		let json = #"{"id":"\#(id.uuidString)","senderNodeID":"f","ownerNodeID":"o","sessionID":"s","sentAt":"2026-12-01T10:00:00Z","kind":"reload"}"#
		struct OlderKinds: Decodable {
			let kind: String
			var isKnown: Bool { ["prompt", "decision", "interrupt", "takeOverPrompt", "takeOver"].contains(kind) }
		}
		#expect(try !JSONDecoder().decode(OlderKinds.self, from: Data(json.utf8)).isKnown)
		#expect(try SessionCommand.decode(Data(json.utf8)).kind == .reload)
	}

	@Test func reloadResultsRoundTrip() throws {
		let failed = SessionCommandResult(commandID: id, sessionID: "s", outcome: .rejected(.reloadFailed, detail: "Session is working in Desktop app"))
		#expect(try SessionCommandResult.decode(failed.encoded()) == failed)
		let current = SessionCommandResult(commandID: id, sessionID: "s", outcome: .rejected(.upToDate))
		#expect(try SessionCommandResult.decode(current.encoded()) == current)
		#expect(try #require(String(data: current.encoded(), encoding: .utf8)).contains(#""reason":"upToDate""#))
	}
}
