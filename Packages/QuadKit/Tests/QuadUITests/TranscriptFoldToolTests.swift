import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TranscriptFoldToolTests {
	@Test func pairsToolResultWithToolUse() throws {
		var fold = TranscriptFold()
		for message in try Fixtures.streamMessages("stream-turn-synthesized") { fold.apply(message) }
		#expect(fold.toolCalls.count == 1)
		let call = try #require(fold.toolCalls.first)
		#expect(call.name == "Write")
		#expect(call.input["file_path"]?.stringValue == "/private/tmp/quadnode-probe/hello.txt")
		#expect(call.result?.text == "File created successfully at: /private/tmp/quadnode-probe/hello.txt")
		#expect(call.result?.structured?["type"]?.stringValue == "create")
		#expect(call.result?.isError == false)
	}

	@Test func streamedToolInputIsParsedAtBlockStop() throws {
		var fold = TranscriptFold()
		let messages = try Fixtures.streamMessages("stream-turn-synthesized")
		let stop = try #require(messages.firstIndex {
			if case .partial(let partial) = $0, case .contentBlockStop(2) = partial.event { true } else { false }
		})
		messages[...stop].forEach { fold.apply($0) }
		let call = try #require(fold.toolCalls.first)
		#expect(!call.isStreaming)
		#expect(call.input["content"]?.stringValue == "hi\n")
	}

	@Test func historyPairsResultsAndShowsDiffs() throws {
		let items = Transcript(sessionId: "s", entries: try Fixtures.transcript("transcript-sample")).items
		let fold = TranscriptFold(history: items)
		let calls = fold.toolCalls
		#expect(calls.map(\.name) == ["Edit", "Bash", "Tool result"], "a result whose tool_use is missing gets its own card")
		#expect(calls.allSatisfy { $0.result != nil })
		let diff = try #require(calls.first?.diffs.first)
		#expect(diff.diff.addedCount == 2)
		#expect(diff.diff.removedCount == 2)
	}

	@Test func recordedPermissionFlowAttachesResult() throws {
		var fold = TranscriptFold()
		var sawApproval = false
		for message in try Fixtures.streamMessages("control-can-use-tool-recorded") {
			fold.apply(message)
			if let approval = fold.pendingApprovals.first {
				sawApproval = true
				#expect(approval.request.toolName == "Write")
				fold.resolveApproval(approval.id)
			}
		}
		#expect(sawApproval)
		#expect(fold.toolCalls.first?.result?.text.hasPrefix("File created successfully") == true)
		#expect(fold.sessionId == "8f7b8f92-5fa5-4e87-8543-657aa918debe")
	}
}
