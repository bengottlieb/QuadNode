import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// The one-line reason the status board shows on a Needs You card.
struct TranscriptFoldAttentionTests {
	@Test func noReasonWhenNothingWaits() {
		#expect(TranscriptFold().attentionReason == nil)
	}

	@Test func pendingApprovalsNameTheFirstToolAndCountTheRest() throws {
		var fold = TranscriptFold()
		let messages = try Fixtures.streamMessages("control-can-use-tool-synthesized")
		fold.apply(messages[0])
		#expect(fold.attentionReason == "Approve Write")
		fold.apply(messages[1])
		#expect(fold.attentionReason == "Approve Write and 1 more")
	}

	@Test func blockedPromptsGiveTheHookReason() throws {
		var fold = TranscriptFold()
		fold.appendUserText("rm everything")
		for message in try TranscriptFoldBlockedTests.blocked("No destructive prompts") { fold.apply(message) }
		#expect(fold.attentionReason == "Prompt blocked: No destructive prompts")
	}

	@Test func guardBlocksSayTheSessionContinuedElsewhere() throws {
		var fold = TranscriptFold()
		fold.appendUserText("hello")
		for message in try TranscriptFoldBlockedTests.blocked(SessionGuard.blockReason) { fold.apply(message) }
		#expect(fold.attentionReason == "Continued elsewhere — reload to send")
	}

	@Test func aLoneAskUserQuestionApprovalIsTheReasonLine() throws {
		var fold = TranscriptFold()
		let line = #"{"type":"control_request","request_id":"r1","request":{"subtype":"can_use_tool","tool_name":"AskUserQuestion","input":{"questions":[{"question":"Which size?\nPick one.","options":[{"label":"Small"}]}]},"tool_use_id":"toolu_1"}}"#
		fold.apply(try JSONLines.decode(StreamMessage.self, from: Data(line.utf8)))
		#expect(fold.attentionReason == "Which size? Pick one.")
	}
}
