import Foundation

extension TurnSummary {
	/// e.g. `$0.0123 · 4.2s · ↑1.2k in · ↓340 out · 18k cached read · 2.1k cache write`; zero or missing parts are left out.
	public var footnote: String {
		var parts: [String] = []
		if let costUSD, costUSD > 0 { parts.append(costUSD.formatted(.currency(code: "USD").precision(.fractionLength(2...4)))) }
		if let durationMs, durationMs > 0 { parts.append(Self.duration(durationMs)) }
		if let inputTokens, inputTokens > 0 { parts.append("↑\(Self.compact(inputTokens)) in") }
		if let outputTokens, outputTokens > 0 { parts.append("↓\(Self.compact(outputTokens)) out") }
		if let cacheReadTokens, cacheReadTokens > 0 { parts.append("\(Self.compact(cacheReadTokens)) cached read") }
		if let cacheWriteTokens, cacheWriteTokens > 0 { parts.append("\(Self.compact(cacheWriteTokens)) cache write") }
		return parts.joined(separator: " · ")
	}

	/// 340 → `340`, 1_234 → `1.2k`, 18_000 → `18k`, 2_500_000 → `2.5M`.
	static func compact(_ count: Int) -> String {
		switch count {
		case ..<1_000: "\(count)"
		case ..<10_000: trimmed(Double(count) / 1_000) + "k"
		case ..<1_000_000: "\(count / 1_000)k"
		default: trimmed(Double(count) / 1_000_000) + "M"
		}
	}

	/// 4_210 → `4.2s`, 65_000 → `1m 5s`.
	static func duration(_ milliseconds: Int) -> String {
		let seconds = Double(milliseconds) / 1_000
		guard seconds >= 60 else { return trimmed(seconds) + "s" }
		return "\(Int(seconds) / 60)m \(Int(seconds) % 60)s"
	}

	private static func trimmed(_ value: Double) -> String {
		let text = String(format: "%.1f", value)
		return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
	}
}
