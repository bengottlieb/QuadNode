import Foundation

/// One raw transcript line on its way to another node.
public enum TranscriptLine {
	/// `line` as it is when it's at most `budget` bytes. A longer one (base64 images and big tool results make single
	/// lines of several MB) is decoded as `JSONValue` and its long strings cut to a prefix plus a `[truncated N bytes]`
	/// marker, shorter each round, until it fits: still valid JSON with the same structure, so it still decodes as the
	/// same `TranscriptEntry`. If cutting strings isn't enough (or it isn't JSON), only its top-level scalar fields are kept.
	public static func fitted(_ line: Data, budget: Int) -> Data {
		guard line.count > budget else { return line }
		guard let value = try? JSONDecoder().decode(JSONValue.self, from: line) else { return placeholder(line.count) }
		var limit = max(budget / 2, 1)
		while limit >= 16 {
			if let data = encoded(value.truncatingStrings(longerThan: limit)), data.count <= budget { return data }
			limit /= 2
		}
		if let data = encoded(value.topLevelScalars), data.count <= budget { return data }
		return placeholder(line.count)
	}

	private static func encoded(_ value: JSONValue) -> Data? {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
		return try? encoder.encode(value)
	}

	/// An entry of an unknown type in place of a line that couldn't be shrunk.
	private static func placeholder(_ count: Int) -> Data {
		Data(#"{"type":"truncated-line","bytes":\#(count)}"#.utf8)
	}
}

extension JSONValue {
	/// Every string longer than `limit` UTF-8 bytes cut to about `limit` bytes plus a marker saying how much was cut.
	func truncatingStrings(longerThan limit: Int) -> JSONValue {
		switch self {
		case .string(let text) where text.utf8.count > limit:
			var kept = String.UnicodeScalarView()
			var keptBytes = 0
			for scalar in text.unicodeScalars {
				guard keptBytes + UTF8.width(scalar) <= limit else { break }
				kept.append(scalar)
				keptBytes += UTF8.width(scalar)
			}
			return .string(String(kept) + "…[truncated \(text.utf8.count - keptBytes) bytes]")
		case .array(let values): return .array(values.map { $0.truncatingStrings(longerThan: limit) })
		case .object(let fields): return .object(fields.mapValues { $0.truncatingStrings(longerThan: limit) })
		default: return self
		}
	}

	/// An object with only its fields that aren't arrays or objects (`type`, `uuid`, `parentUuid`, …).
	var topLevelScalars: JSONValue {
		guard case .object(let fields) = self else { return .object([:]) }
		return .object(fields.filter { _, value in value.arrayValue == nil && value.objectValue == nil }.mapValues { $0.truncatingStrings(longerThan: 256) })
	}
}
