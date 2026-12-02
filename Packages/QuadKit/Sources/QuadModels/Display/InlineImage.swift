import Foundation

/// An image block's bytes, when they're inline (base64 `source`) and small enough to keep for a thumbnail.
/// Equality compares size and a hash of the bytes, so diffing rows doesn't compare whole images.
public struct InlineImage: Sendable, Hashable {
	public let data: Data
	private let fingerprint: Int

	public static let maxBytes = 2_000_000

	public init(data: Data) {
		self.data = data
		self.fingerprint = data.hashValue
	}

	/// From an `image` content block (`{"type":"image","source":{"type":"base64","data":…}}`).
	public init?(block: JSONValue) {
		let source = block["source"]
		guard source?["type"]?.stringValue == "base64", let base64 = source?["data"]?.stringValue,
		      base64.utf8.count * 3 / 4 <= Self.maxBytes, let data = Data(base64Encoded: base64) else { return nil }
		self.init(data: data)
	}

	public static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.data.count == rhs.data.count && lhs.fingerprint == rhs.fingerprint
	}

	public func hash(into hasher: inout Hasher) {
		hasher.combine(data.count)
		hasher.combine(fingerprint)
	}
}
