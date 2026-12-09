import Foundation
import Testing
@testable import QuadModels

/// `SessionUsage(entries:)` over `transcript-turn-usage`: response A has two entries sharing `msg_A` (the last usage
/// counts once), then B; the second turn has C.
struct SessionUsageTests {
	@Test func countsEachResponseOnce() throws {
		let usage = SessionUsage(entries: try Fixtures.transcript("transcript-turn-usage"))
		#expect(usage.tokensByModel.keys.sorted() == ["claude-haiku-5-5"])
		#expect(usage.tokens == TokenCounts(input: 15, output: 51, cacheRead: 3500, cacheWrite: 250))
	}

	@Test func sumsTurnDurations() throws {
		let usage = SessionUsage(entries: try Fixtures.transcript("transcript-turn-usage"))
		#expect(usage.turnCount == 2)
		#expect(usage.workingTime == 5)
		#expect(usage.span == 6)
	}

	@Test func estimatesCostWithCacheTokens() throws {
		let usage = SessionUsage(entries: try Fixtures.transcript("transcript-turn-usage"))
		let expected = (15 * 0.10 + 51 * 0.50 + 3500 * 0.01 + 250 * 0.125) / 1_000_000
		#expect(abs((usage.estimatedCostUSD ?? 0) - expected) < 1e-12)
	}

	@Test func readsOneHourCacheWrites() throws {
		let line = #"{"type":"assistant","uuid":"a","timestamp":"2026-11-30T10:00:00.000Z","message":{"id":"m","role":"assistant","model":"claude-opus-5-5","content":[],"usage":{"input_tokens":1,"output_tokens":2,"cache_read_input_tokens":3,"cache_creation_input_tokens":10,"cache_creation":{"ephemeral_5m_input_tokens":4,"ephemeral_1h_input_tokens":6}}}}"#
		let usage = SessionUsage(entries: [try JSONLines.decode(TranscriptEntry.self, from: Data(line.utf8))])
		#expect(usage.tokens == TokenCounts(input: 1, output: 2, cacheRead: 3, cacheWrite: 10, cacheWrite1h: 6))
		#expect(usage.turnCount == 0)
	}

	/// The newest `cost-state` line is the one source of the cost (as on the sidebar) and of the tokens.
	@Test func prefersTheNewestCostState() throws {
		var entries = try Fixtures.transcript("transcript-turn-usage")
		func costState(_ total: Double, output: Int) -> String {
			#"{"type":"cost-state","sessionId":"s","totalCostUSD":\#(total),"modelUsage":{"claude-opus-5-5":{"inputTokens":1,"outputTokens":\#(output),"cacheReadInputTokens":3,"cacheCreationInputTokens":10,"cacheCreationEphemeral1hInputTokens":6,"costUSD":\#(total)}}}"#
		}
		entries += try [costState(1.5, output: 2), costState(2.25, output: 20)].map { try JSONLines.decode(TranscriptEntry.self, from: Data($0.utf8)) }
		let usage = SessionUsage(entries: entries)
		#expect(usage.reportedCostUSD == 2.25)
		#expect(usage.costUSD == 2.25)
		#expect(usage.tokensByModel == ["claude-opus-5-5": TokenCounts(input: 1, output: 20, cacheRead: 3, cacheWrite: 10, cacheWrite1h: 6)])
		#expect(usage.turnCount == 2)
	}

	@Test func estimatesWithoutCostState() throws {
		let usage = SessionUsage(entries: try Fixtures.transcript("transcript-turn-usage"))
		#expect(usage.reportedCostUSD == nil)
		#expect(usage.costUSD == usage.estimatedCostUSD)
	}
}

struct ModelPricingTests {
	@Test func pricesCacheTokens() throws {
		let price = try #require(ModelPricing.price(for: "claude-opus-5-5"))
		let million = 1_000_000
		let tokens = TokenCounts(input: million, output: million, cacheRead: million, cacheWrite: 2 * million, cacheWrite1h: million)
		// 4 input + 20 output + 0.20 cache read + 5 (5-minute write, 1.25x) + 8 (1-hour write, 2x)
		#expect(abs(price.cost(of: tokens) - 37.2) < 1e-9)
	}

	@Test func sumsMixedModels() {
		let million = 1_000_000
		let usage = SessionUsage(tokensByModel: ["claude-opus-5-5": TokenCounts(output: million), "claude-sonnet-5-5-20261001": TokenCounts(input: million, cacheRead: million)])
		#expect(abs((usage.estimatedCostUSD ?? 0) - (20 + 2 + 0.10)) < 1e-9)
	}

	@Test func matchesFamilyPrefixes() {
		#expect(ModelPricing.price(for: "claude-opus-5-5")?.input == 4)
		#expect(ModelPricing.price(for: "claude-opus-5")?.input == 5)
		#expect(ModelPricing.price(for: "claude-haiku-4-5-20251001")?.input == 1)
		#expect(ModelPricing.price(for: "claude-opus-4-8[1m]")?.input == 5)
		#expect(ModelPricing.price(for: "us.anthropic.claude-sonnet-5-5")?.input == 2)
		#expect(ModelPricing.price(for: "claude-opus-5-7") == nil)
		#expect(ModelPricing.price(for: "gpt-5") == nil)
	}

	@Test func unknownModelHasTokensButNoCost() {
		let usage = SessionUsage(tokensByModel: ["claude-opus-5-5": TokenCounts(output: 10), "claude-future-9": TokenCounts(input: 5)])
		#expect(usage.tokens.total == 15)
		#expect(usage.estimatedCostUSD == nil)
		#expect(SessionUsage(turnCount: 1).estimatedCostUSD == nil)
	}
}
