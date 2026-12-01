import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct TurnFootnoteTests {
	@Test func formatsCompactlyAndHidesZeros() {
		let summary = TurnSummary(isError: false, durationMs: 4_210, costUSD: 0.0123, inputTokens: 1_234, outputTokens: 340, cacheReadTokens: 18_000, cacheWriteTokens: 2_100)
		#expect(summary.footnote == "$0.0123 · 4.2s · ↑1.2k in · ↓340 out · 18k cached read · 2.1k cache write")
		#expect(TurnSummary(isError: false, durationMs: 65_000, costUSD: 0, inputTokens: 4, outputTokens: 0).footnote == "1m 5s · ↑4 in")
		#expect(TurnSummary.compact(2_500_000) == "2.5M")
		#expect(TurnSummary.compact(1_000) == "1k")
	}

	@Test func recordedTurnUsesItsUsage() throws {
		var fold = TranscriptFold()
		for message in try Fixtures.streamMessages("control-can-use-tool-recorded") { fold.apply(message) }
		guard case .turnEnd(let summary) = fold.items.last?.kind else { Issue.record("expected turn end"); return }
		#expect(summary.footnote == "$0.0056 · 4.2s · ↑4 in · ↓448 out · 47k cached read · 24k cache write")
	}

	/// `total_cost_usd` is cumulative for the process; each footnote shows its own turn's share.
	@Test func costIsPerTurn() throws {
		var fold = TranscriptFold()
		for total in [0.0045, 0.0086] {
			fold.apply(try JSONLines.decode(StreamMessage.self, from: #"{"type":"result","subtype":"success","is_error":false,"total_cost_usd":\#(total),"usage":{"input_tokens":2,"output_tokens":3}}"#))
		}
		let costs = fold.items.compactMap { if case .turnEnd(let summary) = $0.kind { summary.costUSD } else { nil } }
		#expect(costs.count == 2)
		#expect(abs(costs[0] - 0.0045) < 1e-9 && abs(costs[1] - 0.0041) < 1e-9)
	}
}
