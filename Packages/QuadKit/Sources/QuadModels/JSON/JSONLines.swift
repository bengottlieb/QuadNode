import Foundation

/// Helpers for newline-delimited JSON (transcripts on disk and the CLI's stdin/stdout).
public enum JSONLines {
	/// Splits a buffer into non-empty lines (without the trailing newline).
	public static func lines(in data: Data) -> [Data] {
		data.split(separator: UInt8(ascii: "\n")).filter { !$0.allSatisfy(isWhitespace) }.map { Data($0) }
	}

	public static func decode<T: Decodable>(_ type: T.Type, from line: Data) throws -> T {
		try JSONDecoder().decode(type, from: line)
	}

	public static func decode<T: Decodable>(_ type: T.Type, from line: String) throws -> T {
		try decode(type, from: Data(line.utf8))
	}

	/// One line of JSON with a trailing newline, ready to write to the CLI's stdin.
	public static func encode<T: Encodable>(_ value: T) throws -> Data {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.withoutEscapingSlashes]
		var data = try encoder.encode(value)
		data.append(UInt8(ascii: "\n"))
		return data
	}

	private static func isWhitespace(_ byte: UInt8) -> Bool {
		byte == UInt8(ascii: " ") || byte == UInt8(ascii: "\t") || byte == UInt8(ascii: "\r")
	}
}

/// Coding key that accepts any string, for peeking at a `type` field before deciding how to decode.
struct AnyCodingKey: CodingKey {
	let stringValue: String
	let intValue: Int?

	init(_ string: String) { stringValue = string; intValue = nil }
	init?(stringValue: String) { self.init(stringValue) }
	init?(intValue: Int) { stringValue = String(intValue); self.intValue = intValue }
}

extension Decoder {
	/// The value of a string field on this object, or nil when absent or not a string.
	func peekString(_ key: String) -> String? {
		guard let container = try? container(keyedBy: AnyCodingKey.self) else { return nil }
		return try? container.decodeIfPresent(String.self, forKey: AnyCodingKey(key))
	}

	func rawJSON() -> JSONValue {
		(try? JSONValue(from: self)) ?? .null
	}
}
