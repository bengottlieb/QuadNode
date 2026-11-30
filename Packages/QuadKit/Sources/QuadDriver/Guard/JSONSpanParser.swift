import Foundation

/// Structural JSON scanner behind `JSONSpan.parse`: records where each value starts and ends.
struct JSONSpanParser {
	struct Malformed: Error {}

	let bytes: [UInt8]
	var index = 0

	mutating func parseDocument() throws -> JSONSpan {
		let value = try parseValue()
		skipWhitespace()
		guard index == bytes.count else { throw Malformed() }
		return value
	}

	mutating func parseValue() throws -> JSONSpan {
		skipWhitespace()
		guard index < bytes.count else { throw Malformed() }
		let start = index
		switch bytes[index] {
		case UInt8(ascii: "{"):
			let kind = try parseObject()
			return JSONSpan(range: start..<index, kind: kind)
		case UInt8(ascii: "["):
			let kind = try parseArray()
			return JSONSpan(range: start..<index, kind: kind)
		case UInt8(ascii: "\""): try skipString()
		default: while index < bytes.count, !Self.delimiters.contains(bytes[index]) { index += 1 }
		}
		guard index > start else { throw Malformed() }
		return JSONSpan(range: start..<index, kind: .scalar)
	}

	private mutating func parseObject() throws -> JSONSpan.Kind {
		index += 1
		var members: [JSONSpan.Member] = []
		while true {
			skipWhitespace()
			guard index < bytes.count else { throw Malformed() }
			if bytes[index] == UInt8(ascii: "}") { index += 1; return .object(members) }
			if !members.isEmpty { try expect(","); skipWhitespace() }
			let keyStart = index
			try skipString()
			let key = try Self.decodeKey(bytes[keyStart..<index])
			skipWhitespace()
			try expect(":")
			members.append(JSONSpan.Member(key: key, keyStart: keyStart, value: try parseValue()))
		}
	}

	private mutating func parseArray() throws -> JSONSpan.Kind {
		index += 1
		var elements: [JSONSpan] = []
		while true {
			skipWhitespace()
			guard index < bytes.count else { throw Malformed() }
			if bytes[index] == UInt8(ascii: "]") { index += 1; return .array(elements) }
			if !elements.isEmpty { try expect(",") }
			elements.append(try parseValue())
		}
	}

	private mutating func skipString() throws {
		guard index < bytes.count, bytes[index] == UInt8(ascii: "\"") else { throw Malformed() }
		index += 1
		while index < bytes.count, bytes[index] != UInt8(ascii: "\"") {
			index += bytes[index] == UInt8(ascii: "\\") ? 2 : 1
		}
		guard index < bytes.count else { throw Malformed() }
		index += 1
	}

	private mutating func expect(_ character: Unicode.Scalar) throws {
		guard index < bytes.count, bytes[index] == UInt8(ascii: character) else { throw Malformed() }
		index += 1
	}

	private mutating func skipWhitespace() {
		while index < bytes.count, Self.whitespace.contains(bytes[index]) { index += 1 }
	}

	private static func decodeKey(_ quoted: ArraySlice<UInt8>) throws -> String {
		guard quoted.contains(UInt8(ascii: "\\")) else { return String(decoding: quoted.dropFirst().dropLast(), as: UTF8.self) }
		guard let key = try JSONSerialization.jsonObject(with: Data(quoted), options: .fragmentsAllowed) as? String else { throw Malformed() }
		return key
	}

	private static let whitespace: Set<UInt8> = [0x20, 0x09, 0x0A, 0x0D]
	private static let delimiters: Set<UInt8> = whitespace.union([UInt8(ascii: ","), UInt8(ascii: "}"), UInt8(ascii: "]")])
}
