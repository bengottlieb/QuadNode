import Foundation

/// Token counts of one or more API responses.
public struct TokenCounts: Sendable, Hashable {
	public var input = 0
	public var output = 0
	public var cacheRead = 0
	/// All cache writes, 5-minute and 1-hour.
	public var cacheWrite = 0
	/// The part of `cacheWrite` written for an hour.
	public var cacheWrite1h = 0

	public init(input: Int = 0, output: Int = 0, cacheRead: Int = 0, cacheWrite: Int = 0, cacheWrite1h: Int = 0) {
		self.input = input
		self.output = output
		self.cacheRead = cacheRead
		self.cacheWrite = cacheWrite
		self.cacheWrite1h = cacheWrite1h
	}

	public var total: Int { input + output + cacheRead + cacheWrite }

	mutating func add(_ usage: Usage) {
		input += usage.inputTokens ?? 0
		output += usage.outputTokens ?? 0
		cacheRead += usage.cacheReadInputTokens ?? 0
		let write = usage.cacheCreationInputTokens ?? 0
		cacheWrite += write
		cacheWrite1h += min(write, usage.cacheCreation?.ephemeral1hInputTokens ?? 0)
	}

	mutating func add(_ other: TokenCounts) {
		input += other.input
		output += other.output
		cacheRead += other.cacheRead
		cacheWrite += other.cacheWrite
		cacheWrite1h += other.cacheWrite1h
	}
}

/// A whole session's usage for the inspector: tokens per model, the time it spans and the time the agent worked.
public struct SessionUsage: Sendable, Hashable {
	/// Tokens per model id; empty when the history carries no token counts (Codex).
	public var tokensByModel: [String: TokenCounts] = [:]
	public var firstAt: Date?
	public var lastAt: Date?
	/// Sum of turn durations: each prompt to the turn's last response.
	public var workingTime: TimeInterval = 0
	public var turnCount = 0
	/// The CLI's own total from the newest `cost-state` line: the figure the sidebar and board show.
	public var reportedCostUSD: Double?

	public init(tokensByModel: [String: TokenCounts] = [:], firstAt: Date? = nil, lastAt: Date? = nil, workingTime: TimeInterval = 0, turnCount: Int = 0, reportedCostUSD: Double? = nil) {
		self.tokensByModel = tokensByModel
		self.reportedCostUSD = reportedCostUSD
		self.firstAt = firstAt
		self.lastAt = lastAt
		self.workingTime = workingTime
		self.turnCount = turnCount
	}

	public var tokens: TokenCounts {
		tokensByModel.values.reduce(into: TokenCounts()) { $0.add($1) }
	}

	public var span: TimeInterval? {
		guard let firstAt, let lastAt else { return nil }
		return lastAt.timeIntervalSince(firstAt)
	}

	/// The session's cost at API prices: the CLI's reported total when the transcript has one (so it matches the
	/// sidebar and board), else `estimatedCostUSD`.
	public var costUSD: Double? { reportedCostUSD ?? estimatedCostUSD }

	/// Cost at API list prices (`ModelPricing`), summed per model; nil when there are no tokens or any model with tokens
	/// has no price. Only a fallback for transcripts without a `cost-state` line.
	public var estimatedCostUSD: Double? {
		let used = tokensByModel.filter { $0.value.total > 0 }
		guard !used.isEmpty else { return nil }
		var cost = 0.0
		for (model, tokens) in used {
			guard let price = ModelPricing.price(for: model) else { return nil }
			cost += price.cost(of: tokens)
		}
		return cost
	}

	/// Nothing worth showing: no tokens, no turns and no times.
	public var isEmpty: Bool { tokens.total == 0 && turnCount == 0 && span == nil }
}
