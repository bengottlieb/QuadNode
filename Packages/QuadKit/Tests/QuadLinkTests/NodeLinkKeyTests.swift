import Foundation
import Testing
@testable import QuadLink

struct NodeLinkKeyTests {
	@Test func derivationIsDeterministicAndThirtyTwoBytes() {
		let key = NodeLinkKey.derive(fromRecordName: "_0123456789abcdef0123456789abcdef")
		#expect(key.count == 32)
		#expect(NodeLinkKey.derive(fromRecordName: "_0123456789abcdef0123456789abcdef") == key)
	}

	@Test func differentRecordNamesGiveDifferentKeys() {
		let names = ["_a", "_b", "_0123456789abcdef0123456789abcdef", "_0123456789abcdef0123456789abcdeF", ""]
		#expect(Set(names.map(NodeLinkKey.derive(fromRecordName:))).count == names.count)
	}

	@Test func keyIsNotTheRecordName() {
		let name = String(repeating: "x", count: 32)
		#expect(NodeLinkKey.derive(fromRecordName: name) != Data(name.utf8))
	}
}
