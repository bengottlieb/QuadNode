import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TranscriptFoldStreamingTests {
	@Test func streamingTextGrowsThenIsReplacedByFinalMessage() throws {
		var fold = TranscriptFold()
		fold.appendUserText("Create hello.txt here containing hi")
		var snapshots: [String] = []
		for message in try Fixtures.streamMessages("stream-turn-synthesized") {
			fold.apply(message)
			if let text = fold.assistantTexts.first { snapshots.append(text) }
		}
		#expect(snapshots.contains("Creating "))
		#expect(snapshots.contains("Creating it now."))
		#expect(snapshots.firstIndex(of: "Creating ")! < snapshots.firstIndex(of: "Creating it now.")!)
		#expect(fold.assistantTexts == ["Creating it now.", "Done."])
		#expect(fold.items.allSatisfy { !$0.isStreaming })
		#expect(Set(fold.items.map(\.id)).count == fold.items.count)
	}

	@Test func thinkingStreamsAndIsKept() throws {
		var fold = TranscriptFold()
		for message in try Fixtures.streamMessages("stream-turn-synthesized") { fold.apply(message) }
		let thinking = fold.items.compactMap { if case .thinking(let text, _) = $0.kind { text } else { nil } }
		#expect(thinking == ["The user wants a file."])
	}

	/// Real CLI output sends the final `assistant` message before `content_block_stop`.
	@Test func recordedTurnProducesOneFinalMessage() throws {
		var fold = TranscriptFold()
		fold.appendUserText("Say ok")
		for message in try Fixtures.streamMessages("stream-turn-recorded") { fold.apply(message) }
		#expect(fold.assistantTexts == ["ok"])
		#expect(!fold.isTurnRunning)
		guard case .turnEnd(let summary) = fold.items.last?.kind else { Issue.record("expected turn end"); return }
		#expect(!summary.isError)
	}

	@Test func turnRunsUntilResult() throws {
		var fold = TranscriptFold()
		fold.appendUserText("hi")
		#expect(fold.isTurnRunning)
		let messages = try Fixtures.streamMessages("stream-turn-synthesized")
		messages.dropLast(2).forEach { fold.apply($0) }
		#expect(fold.isTurnRunning)
		messages.suffix(2).forEach { fold.apply($0) }
		#expect(!fold.isTurnRunning)
		guard case .turnEnd(let summary) = fold.items.last?.kind else { Issue.record("expected turn end"); return }
		#expect(summary.costUSD == 0.00042)
		#expect(summary.durationMs == 2310)
	}
}

extension TranscriptFold {
	var assistantTexts: [String] {
		items.compactMap { if case .assistant(let text, _) = $0.kind { text } else { nil } }
	}

	var toolCalls: [ToolCall] {
		items.compactMap { if case .tool(let call) = $0.kind { call } else { nil } }
	}
}
