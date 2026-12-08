import Foundation

/// Parsed Markdown by its source text, so a row scrolled back into view, or redrawn as a followed transcript grows,
/// isn't parsed again. Thread-safe (`NSCache`); entries are evicted by count and under memory pressure.
final class MarkdownCache<Value>: @unchecked Sendable {
	private final class Box {
		let value: Value

		init(_ value: Value) {
			self.value = value
		}
	}

	private let cache = NSCache<NSString, Box>()

	init(countLimit: Int) {
		cache.countLimit = countLimit
	}

	func value(for text: String, make: (String) -> Value) -> Value {
		let key = text as NSString
		if let box = cache.object(forKey: key) { return box.value }
		let value = make(text)
		cache.setObject(Box(value), forKey: key)
		return value
	}
}

extension MarkdownParser {
	private static let cache = MarkdownCache<[MarkdownBlock]>(countLimit: 1_000)

	/// `blocks(_:)`, cached by text, for views.
	static func cachedBlocks(_ text: String) -> [MarkdownBlock] {
		cache.value(for: text, make: blocks)
	}
}
