import Foundation

/// The CLI's own running totals: a `cost-state` line (`totalCostUSD`, per-model `modelUsage`), which it rewrites as
/// the session goes on and restores on resume. Its cost is the same figure the sidebar and board show
/// (`SessionSummary.costUSD`), and its tokens include subagents and side calls whose responses aren't in the
/// transcript, so it is preferred over summing the transcript whenever a session has one.
struct CostState {
	let totalCostUSD: Double?
	let tokensByModel: [String: TokenCounts]

	init?(_ entry: TranscriptUnknownEntry) {
		guard entry.type == "cost-state" else { return nil }
		totalCostUSD = entry.raw["totalCostUSD"]?.doubleValue
		var tokens: [String: TokenCounts] = [:]
		for (model, usage) in entry.raw["modelUsage"]?.objectValue ?? [:] {
			func count(_ key: String) -> Int { Int(usage[key]?.doubleValue ?? 0) }
			let counts = TokenCounts(input: count("inputTokens"), output: count("outputTokens"), cacheRead: count("cacheReadInputTokens"), cacheWrite: count("cacheCreationInputTokens"), cacheWrite1h: count("cacheCreationEphemeral1hInputTokens"))
			if counts.total > 0 { tokens[model] = counts }
		}
		tokensByModel = tokens
	}
}
