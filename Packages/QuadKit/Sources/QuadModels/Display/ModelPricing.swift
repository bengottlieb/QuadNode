import Foundation

/// A model's API list price in USD per million tokens. Cache writes are priced from the input rate: 1.25x for
/// 5-minute writes, 2x for 1-hour writes.
public struct ModelPrice: Sendable, Hashable {
	public let input: Double
	public let output: Double
	public let cacheRead: Double

	public init(input: Double, output: Double, cacheRead: Double? = nil) {
		self.input = input
		self.output = output
		self.cacheRead = cacheRead ?? input * 0.1
	}

	/// What the tokens cost at this price.
	public func cost(of tokens: TokenCounts) -> Double {
		let write1h = Double(tokens.cacheWrite1h), write5m = Double(tokens.cacheWrite - tokens.cacheWrite1h)
		let perMillion = Double(tokens.input) * input + Double(tokens.output) * output + Double(tokens.cacheRead) * cacheRead
			+ write5m * input * 1.25 + write1h * input * 2
		return perMillion / 1_000_000
	}
}

/// First-party API list prices per model family, for an estimate only: most sessions run on a subscription, and
/// long-context surcharges, fast mode and batch discounts are ignored.
public enum ModelPricing {
	/// When the table was taken from Anthropic's published prices.
	public static let asOf = "2026-11-03"

	static let table: [(id: String, price: ModelPrice)] = [
		("claude-fable-5-2", ModelPrice(input: 8, output: 40, cacheRead: 0.20)),
		("claude-mythos-5-2", ModelPrice(input: 8, output: 40, cacheRead: 0.20)),
		("claude-fable-5-1", ModelPrice(input: 10, output: 50, cacheRead: 0.25)),
		("claude-mythos-5-1", ModelPrice(input: 10, output: 50, cacheRead: 0.25)),
		("claude-fable-5", ModelPrice(input: 10, output: 50, cacheRead: 1)),
		("claude-mythos-5", ModelPrice(input: 10, output: 50, cacheRead: 1)),
		("claude-opus-5-5", ModelPrice(input: 4, output: 20, cacheRead: 0.20)),
		("claude-opus-5", ModelPrice(input: 5, output: 25)),
		("claude-opus-4-8", ModelPrice(input: 5, output: 25)),
		("claude-opus-4-7", ModelPrice(input: 5, output: 25)),
		("claude-opus-4-6", ModelPrice(input: 5, output: 25)),
		("claude-sonnet-5-5", ModelPrice(input: 2, output: 10, cacheRead: 0.10)),
		("claude-sonnet-5", ModelPrice(input: 2, output: 10)),
		("claude-sonnet-4-6", ModelPrice(input: 3, output: 15)),
		("claude-haiku-5-5", ModelPrice(input: 0.10, output: 0.50)),
		("claude-haiku-4-5", ModelPrice(input: 1, output: 5)),
	]

	/// The price of a model id: the longest family id it starts with, followed by nothing, a date (`-2025…`) or a
	/// variant suffix (`[1m]`, `@…`), so `claude-opus-5-5` isn't priced as `claude-opus-5`. Provider prefixes
	/// (`us.anthropic.`) are ignored. Nil for an unknown model.
	public static func price(for model: String) -> ModelPrice? {
		guard let start = model.range(of: "claude-")?.lowerBound else { return nil }
		let id = model[start...]
		let matches = table.filter { entry in
			guard id.hasPrefix(entry.id) else { return false }
			let rest = id.dropFirst(entry.id.count)
			return rest.isEmpty || rest.hasPrefix("-2") || rest.hasPrefix("[") || rest.hasPrefix("@")
		}
		return matches.max { $0.id.count < $1.id.count }?.price
	}
}
