import Foundation
import Testing
@testable import QuadModels

/// The CLI's predicted next prompt (`prompt_suggestion`, captured live from 2.1.339 after `initialize` asked for
/// suggestions) and how it travels to a follower in the live state (docs/protocol.md §2, §7).
struct PromptSuggestionTests {
	static let captured = #"{"type":"prompt_suggestion","suggestion":"yes, add logging","uuid":"7123d51e-2c8b-454e-abda-57d78c7b237a","session_id":"10bfe503-8995-4f1a-9ff9-77ffcef82ce8","written_at":"2026-12-09T01:32:59.635Z"}"#

	private func decode(_ line: String) throws -> StreamMessage {
		try JSONLines.decode(StreamMessage.self, from: Data(line.utf8))
	}

	@Test func decodesTheCapturedSuggestion() throws {
		#expect(try decode(Self.captured) == .promptSuggestion("yes, add logging"))
	}

	/// An empty suggestion would put a blank placeholder in the composer: it isn't one.
	@Test func anEmptySuggestionStaysUnknown() throws {
		guard case .unknown(let type, _) = try decode(#"{"type":"prompt_suggestion","suggestion":"  "}"#) else { Issue.record("expected unknown"); return }
		#expect(type == "prompt_suggestion")
	}

	@Test func travelsInTheLiveState() throws {
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil, promptSuggestion: "push it")
		#expect(try SessionLiveState.decode(state.encoded()).promptSuggestion == "push it")
	}

	/// An owner that predates suggestions sends none, and the follower's composer keeps its usual placeholder.
	@Test func anOlderOwnerSendsNone() throws {
		let older = Data(#"{"ownerNodeID":"o","sessionID":"s","canControl":true,"isTurnRunning":false,"approvals":[]}"#.utf8)
		#expect(try SessionLiveState.decode(older).promptSuggestion == nil)
	}

	/// Fitting a live state into a frame cuts long strings; a suggestion that long isn't worth showing cut.
	@Test func anOversizedSuggestionIsDroppedWhenFitting() {
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil, promptSuggestion: String(repeating: "x", count: 100))
		#expect(state.truncatingStrings(longerThan: 50).promptSuggestion == nil)
		#expect(state.truncatingStrings(longerThan: 500).promptSuggestion == state.promptSuggestion)
	}
}
