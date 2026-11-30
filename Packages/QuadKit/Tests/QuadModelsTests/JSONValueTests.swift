import Foundation
import Testing
@testable import QuadModels

struct JSONValueTests {
	@Test func decodesEveryKind() throws {
		let value = try JSONLines.decode(JSONValue.self, from: #"{"a":null,"b":true,"c":1.5,"d":"x","e":[1,"y"],"f":{"g":false}}"#)
		#expect(value["a"] == .null)
		#expect(value["b"]?.boolValue == true)
		#expect(value["c"]?.doubleValue == 1.5)
		#expect(value["d"]?.stringValue == "x")
		#expect(value["e"]?.arrayValue?.count == 2)
		#expect(value["f"]?["g"]?.boolValue == false)
	}

	@Test func roundTrips() throws {
		let value = JSONValue.object(["k": .array([.number(1), .string("s"), .null, .bool(true)])])
		let data = try JSONLines.encode(value)
		#expect(try JSONLines.decode(JSONValue.self, from: data) == value)
		#expect(value.jsonString == #"{"k":[1,"s",null,true]}"#)
	}

	@Test func splitsLinesSkippingBlanks() {
		let data = Data("{\"a\":1}\n\n  \n{\"b\":2}\n".utf8)
		#expect(JSONLines.lines(in: data).count == 2)
	}
}
