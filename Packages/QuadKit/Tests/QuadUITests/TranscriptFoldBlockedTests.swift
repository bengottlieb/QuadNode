import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// A UserPromptSubmit hook refusing a prompt, as captured live from 2.1.332 (`system/informational`
/// with `prompt_submit_outcome`, then a `result` with `num_turns: 0`).
struct TranscriptFoldBlockedTests {
	static func blocked(_ reason: String) throws -> [StreamMessage] {
		let outcome = try JSONEncoder().encode(["kind": "blocked_by_hook", "reason": reason])
		let notice = #"{"type":"system","subtype":"informational","content":"UserPromptSubmit operation blocked by hook","level":"warning","prevent_continuation":true,"prompt_submit_outcome":\#(String(decoding: outcome, as: UTF8.self)),"uuid":"u1","session_id":"s1"}"#
		let result = #"{"type":"result","subtype":"success","is_error":false,"num_turns":0,"duration_ms":19,"duration_api_ms":0,"total_cost_usd":0.005,"result":"UserPromptSubmit operation blocked by hook","session_id":"s1","uuid":"u2"}"#
		return try [notice, result].map { try JSONLines.decode(StreamMessage.self, from: Data($0.utf8)) }
	}

	@Test func guardBlockReturnsThePromptAndShowsNoTurn() throws {
		var fold = TranscriptFold()
		fold.appendUserText("hello there")
		for message in try Self.blocked(SessionGuard.blockReason) { fold.apply(message) }
		#expect(fold.items.isEmpty)
		#expect(!fold.isTurnRunning)
		#expect(fold.blockedPrompt?.isContinuedElsewhere == true)
		#expect(fold.takeUnsentPrompt() == "hello there")
		#expect(fold.takeUnsentPrompt() == nil)
		fold.appendUserText("hello there")
		#expect(fold.blockedPrompt == nil)
	}

	/// A helper installed before the rename still gives the old "conversation" wording.
	@Test func legacyGuardReasonStillCountsAsContinuedElsewhere() throws {
		var fold = TranscriptFold()
		fold.appendUserText("hello")
		let legacy = "This conversation was continued in another app since this window loaded it. Reopen or reload it to pick up those turns, or send the same message again to continue anyway."
		for message in try Self.blocked(legacy) { fold.apply(message) }
		#expect(fold.blockedPrompt?.isContinuedElsewhere == true)
	}

	@Test func otherHookBlocksShowTheirReason() throws {
		var fold = TranscriptFold()
		fold.appendUserText("rm everything")
		for message in try Self.blocked("No destructive prompts") { fold.apply(message) }
		#expect(fold.items.map(\.kind) == [.error("A hook blocked the prompt: No destructive prompts")])
		#expect(fold.blockedPrompt?.isContinuedElsewhere == false)
		#expect(fold.takeUnsentPrompt() == "rm everything")
	}

	@Test func theNextResultStillGetsItsFooter() throws {
		var fold = TranscriptFold()
		fold.appendUserText("hi")
		for message in try Self.blocked(SessionGuard.blockReason) { fold.apply(message) }
		fold.appendUserText("hi")
		fold.apply(try Self.blocked("x")[1])
		#expect(fold.items.count == 2)
		guard case .turnEnd = fold.items.last?.kind else { Issue.record("no footer"); return }
	}
}
