import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// Real CLI output (`*-recorded.jsonl`): assistant messages arrive before `content_block_stop`,
/// `can_use_tool` after `message_stop`, thinking streams only token estimates, and bookkeeping
/// events (hooks, rate limits, thinking_tokens, commands_changed, control responses) are interleaved.
struct TranscriptFoldRecordedTests {
	@Test func permissionTurnShowsOnlyMeaningfulRows() throws {
		var fold = TranscriptFold()
		fold.appendUserText("Create hello.txt here containing hi")
		for message in try Fixtures.streamMessages("control-can-use-tool-recorded") {
			fold.apply(message)
			fold.pendingApprovals.forEach { fold.resolveApproval($0.id) }
		}
		let kinds = fold.items.map(\.kind)
		#expect(kinds.count == 5, "user, Write, thinking, text, turn end — got \(kinds)")
		guard kinds.count == 5 else { return }
		#expect(kinds[0] == .user("Create hello.txt here containing hi"))
		guard case .tool(let call) = kinds[1] else { Issue.record("expected the Write call"); return }
		#expect(call.name == "Write" && call.result != nil && !call.isStreaming)
		#expect(kinds[2] == .thinking("", isStreaming: false))
		guard case .assistant(let text, false) = kinds[3] else { Issue.record("expected final text"); return }
		#expect(text.hasPrefix("Created `hello.txt`"))
		guard case .turnEnd(let summary) = kinds[4] else { Issue.record("expected turn end"); return }
		#expect(!summary.isError && summary.costUSD != nil)
	}

	@Test func approvalArrivesAfterTheToolCallIsShown() throws {
		var fold = TranscriptFold()
		for message in try Fixtures.streamMessages("control-can-use-tool-recorded") {
			fold.apply(message)
			if let approval = fold.pendingApprovals.first {
				#expect(fold.toolCalls.map(\.id) == [approval.request.toolUseId])
				#expect(fold.toolCalls.first?.isStreaming == false)
				return
			}
		}
		Issue.record("no approval arrived")
	}

	@Test func streamedTextIsReplacedInPlace() throws {
		var fold = TranscriptFold()
		var ids: Set<String> = []
		for message in try Fixtures.streamMessages("control-can-use-tool-recorded") {
			fold.apply(message)
			fold.items.filter { if case .assistant = $0.kind { true } else { false } }.forEach { ids.insert($0.id) }
		}
		#expect(ids.count == 1)
		#expect(fold.items.allSatisfy { !$0.isStreaming })
	}
}
