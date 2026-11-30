import Foundation

/// An arbitrary JSON value. Used to keep raw JSON for anything we don't model (unknown entry types,
/// tool inputs, `toolUseResult`), so nothing in a transcript or stream is ever lost or fatal.
public enum JSONValue: Sendable, Hashable {
	case null
	case bool(Bool)
	case number(Double)
	case string(String)
	case array([JSONValue])
	case object([String: JSONValue])
}

extension JSONValue: Codable {
	public init(from decoder: Decoder) throws {
		let container = try decoder.singleValueContainer()
		if container.decodeNil() {
			self = .null
		} else if let value = try? container.decode(Bool.self) {
			self = .bool(value)
		} else if let value = try? container.decode(Double.self) {
			self = .number(value)
		} else if let value = try? container.decode(String.self) {
			self = .string(value)
		} else if let value = try? container.decode([JSONValue].self) {
			self = .array(value)
		} else {
			self = .object(try container.decode([String: JSONValue].self))
		}
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.singleValueContainer()
		switch self {
		case .null: try container.encodeNil()
		case .bool(let value): try container.encode(value)
		case .number(let value): try container.encode(value)
		case .string(let value): try container.encode(value)
		case .array(let value): try container.encode(value)
		case .object(let value): try container.encode(value)
		}
	}
}

public extension JSONValue {
	subscript(key: String) -> JSONValue? {
		if case .object(let dictionary) = self { return dictionary[key] }
		return nil
	}

	var stringValue: String? {
		if case .string(let value) = self { return value }
		return nil
	}

	var boolValue: Bool? {
		if case .bool(let value) = self { return value }
		return nil
	}

	var doubleValue: Double? {
		if case .number(let value) = self { return value }
		return nil
	}

	var intValue: Int? { doubleValue.map { Int($0) } }

	var arrayValue: [JSONValue]? {
		if case .array(let value) = self { return value }
		return nil
	}

	var objectValue: [String: JSONValue]? {
		if case .object(let value) = self { return value }
		return nil
	}

	/// Compact JSON text, keys sorted; handy for displaying unknown payloads.
	var jsonString: String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
		guard let data = try? encoder.encode(self) else { return "" }
		return String(decoding: data, as: UTF8.self)
	}
}
