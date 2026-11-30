import Foundation

/// The byte ranges of a JSON document's values, so it can be edited in place without reformatting
/// anything else. Only structure is parsed; validity is checked separately with `JSONSerialization`.
struct JSONSpan {
	enum Kind {
		case object([Member])
		case array([JSONSpan])
		case scalar
	}

	struct Member {
		let key: String
		/// From the key's opening quote.
		let keyStart: Int
		let value: JSONSpan
	}

	let range: Range<Int>
	let kind: Kind

	var members: [Member] {
		if case .object(let members) = kind { return members }
		return []
	}

	var elements: [JSONSpan] {
		if case .array(let elements) = kind { return elements }
		return []
	}

	func member(_ key: String) -> Member? { members.first { $0.key == key } }

	static func parse(_ bytes: [UInt8]) throws -> JSONSpan {
		var parser = JSONSpanParser(bytes: bytes)
		return try parser.parseDocument()
	}
}
