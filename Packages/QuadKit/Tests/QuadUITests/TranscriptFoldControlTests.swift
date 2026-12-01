import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TranscriptFoldControlTests {
	@Test func queuesPermissionRequestsAndDropsCancelled() throws {
		var fold = TranscriptFold()
		let messages = try Fixtures.streamMessages("control-can-use-tool-synthesized")
		fold.apply(messages[0])
		fold.apply(messages[1])
		#expect(fold.pendingApprovals.map(\.request.toolName) == ["Write", "Bash"])
		messages.dropFirst(2).forEach { fold.apply($0) }
		#expect(fold.pendingApprovals.map(\.id) == ["0f1e2d3c-aaaa-4bbb-8ccc-000000000001"])
	}

	@Test func answeringClearsTheRequest() throws {
		var fold = TranscriptFold()
		for message in try Fixtures.streamMessages("control-can-use-tool-synthesized") { fold.apply(message) }
		fold.resolveApproval("0f1e2d3c-aaaa-4bbb-8ccc-000000000001")
		#expect(fold.pendingApprovals.isEmpty)
	}

	@Test func processExitClearsPendingState() throws {
		var fold = TranscriptFold()
		fold.appendUserText("hi")
		for message in try Fixtures.streamMessages("control-can-use-tool-synthesized") { fold.apply(message) }
		fold.finishProcess()
		#expect(fold.pendingApprovals.isEmpty)
		#expect(!fold.isTurnRunning)
	}

	@Test func authFailureIsAnErrorEvenWithSuccessSubtype() throws {
		var fold = TranscriptFold()
		fold.appendUserText("hi")
		for message in try Fixtures.streamMessages("stream-probe-unauthenticated") { fold.apply(message) }
		#expect(fold.needsSignIn)
		#expect(fold.assistantTexts.isEmpty)
		#expect(fold.items.contains { if case .error(let text) = $0.kind { text.contains("Invalid API key") } else { false } })
		guard case .turnEnd(let summary) = fold.items.last?.kind else { Issue.record("expected turn end"); return }
		#expect(summary.isError)
		#expect(!fold.isTurnRunning)
	}

	@Test func errorSubtypeIsAnError() throws {
		var fold = TranscriptFold()
		fold.apply(try JSONLines.decode(StreamMessage.self, from: #"{"type":"result","subtype":"error_max_turns","is_error":false,"session_id":"s"}"#))
		guard case .turnEnd(let summary) = fold.items.last?.kind else { Issue.record("expected turn end"); return }
		#expect(summary.isError)
	}

	@Test func stripsANSIEscapes() {
		#expect("\u{1B}[1mBold\u{1B}[0m and \u{1B}[31mred\u{1B}[39m".strippingANSI == "Bold and red")
	}
}
