import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TranscriptFootnoteTests {
	@Test func storedTurnsEndWithTokenFootnotes() async throws {
		let fold = await TranscriptFold.build(sessionId: "s", entries: try Fixtures.transcript("transcript-turn-usage"))
		let rows: [String] = fold.items.map { item in
			switch item.kind {
			case .user(let text): "user \(text)"
			case .turnEnd(let summary): "footer \(summary.footnote)"
			case .tool(let call): "tool \(call.name)"
			case .assistant(let text, _): "assistant \(text)"
			default: "other"
			}
		}
		#expect(rows == ["user First prompt", "other", "tool Bash", "assistant Done.", "footer ↑13 in · ↓47 out · 2.2k cached read · 250 cache write", "user Second prompt", "assistant Again.", "footer ↑2 in · ↓4 out · 1.3k cached read"])
	}
}
