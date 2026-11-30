import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// The one-line reason the status board shows on a Needs You card.
struct ChatFoldAttentionTests {
	@Test func noReasonWhenNothingWaits() {
		#expect(ChatFold().attentionReason == nil)
	}

	@Test func pendingApprovalsNameTheFirstToolAndCountTheRest() throws {
		var fold = ChatFold()
		let messages = try Fixtures.streamMessages("control-can-use-tool-synthesized")
		fold.apply(messages[0])
		#expect(fold.attentionReason == "Approve Write")
		fold.apply(messages[1])
		#expect(fold.attentionReason == "Approve Write and 1 more")
	}

	@Test func blockedPromptsGiveTheHookReason() throws {
		var fold = ChatFold()
		fold.appendUserText("rm everything")
		for message in try ChatFoldBlockedTests.blocked("No destructive prompts") { fold.apply(message) }
		#expect(fold.attentionReason == "Prompt blocked: No destructive prompts")
	}

	@Test func guardBlocksSayTheSessionContinuedElsewhere() throws {
		var fold = ChatFold()
		fold.appendUserText("hello")
		for message in try ChatFoldBlockedTests.blocked(ConversationGuard.blockReason) { fold.apply(message) }
		#expect(fold.attentionReason == "Continued elsewhere — reload to send")
	}
}
