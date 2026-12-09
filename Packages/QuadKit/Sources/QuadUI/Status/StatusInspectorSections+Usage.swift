import SwiftUI
import QuadModels
import QuadSessions

/// Model, context in use and last compaction from the live status, then the whole session's totals from its
/// transcript: tokens, cost at API prices, turns and times. There is one cost row: the session's `cost-state` total
/// (what the sidebar and board show), from the loaded usage once it's there, else from the live status.
struct UsageSection: View {
	let status: SessionProcessStatus?
	var usage: SessionUsage? = nil

	var body: some View {
		if hasLiveRows || usage != nil {
			Section("Usage") {
				if let status { LiveUsageRows(status: status, showsCost: usage?.costUSD == nil) }
				if let usage { SessionUsageRows(usage: usage) }
			}
		}
	}

	private var hasLiveRows: Bool {
		guard let status else { return false }
		return status.model != nil || status.contextTokens != nil || status.costUSD != nil || status.lastCompactionAt != nil
	}
}

struct LiveUsageRows: View {
	let status: SessionProcessStatus
	let showsCost: Bool

	var body: some View {
		if let model = status.model { LabeledContent("Model", value: model) }
		if let tokens = status.contextTokens {
			LabeledContent("Context", value: "\(tokens.formatted(.number.notation(.compactName))) tokens")
		}
		if let compaction = status.lastCompactionAt {
			LabeledContent("Last compaction") { RelativeTimeText(date: compaction) }
		}
		if showsCost, let cost = status.costUSD { LabeledContent("Cost", value: cost, format: .currency(code: "USD")) }
	}
}

/// The session's totals; token rows only when the history has token counts. The cost is the CLI's reported total, or,
/// for a transcript without one, an estimate from `ModelPricing` when every model is priced.
struct SessionUsageRows: View {
	let usage: SessionUsage

	var body: some View {
		let tokens = usage.tokens
		if tokens.total > 0 {
			TokenRow(title: "Input tokens", count: tokens.input)
			TokenRow(title: "Output tokens", count: tokens.output)
			TokenRow(title: "Cache read", count: tokens.cacheRead)
			TokenRow(title: "Cache write", count: tokens.cacheWrite)
		}
		if let cost = usage.costUSD {
			LabeledContent("Cost", value: "≈ \(cost.formatted(.currency(code: "USD"))) at API prices")
				.help(usage.reportedCostUSD != nil ? "The agent’s own running total at API prices. Subscription use isn’t billed this way." : "Estimated from Anthropic’s API list prices (\(ModelPricing.asOf)), summed per model. Subscription use isn’t billed this way.")
		}
		if usage.turnCount > 0 { LabeledContent("Turns", value: usage.turnCount, format: .number) }
		if usage.workingTime > 0 { LabeledContent("Working time", value: UsageText.duration(usage.workingTime)) }
		if let span = usage.span { LabeledContent("Session span", value: UsageText.duration(span)) }
	}
}

struct TokenRow: View {
	let title: String
	let count: Int

	var body: some View {
		LabeledContent(title, value: count, format: .number.notation(.compactName))
			.monospacedDigit()
			.help(count.formatted(.number))
	}
}

enum UsageText {
	/// "2h 14m", "3m 5s", "12s".
	static func duration(_ interval: TimeInterval) -> String {
		Duration.seconds(max(0, interval.rounded())).formatted(.units(allowed: [.days, .hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2))
	}
}
