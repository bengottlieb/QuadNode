import Foundation
import Testing
@testable import QuadModels

/// `NodeInfo.testHostNodeID` marks a test instance with the id of the Mac it runs on; it goes on the wire only when set,
/// and only instances on that Mac accept such a node.
struct NodeInfoTestInstanceTests {
	@Test func roundTripsAndIsLeftOutWhenNil() throws {
		let test = try JSONEncoder().encode(NodeInfo(id: "t", name: "Studio", appVersion: "1", testHostNodeID: "mac"))
		#expect(String(decoding: test, as: UTF8.self).contains(#""testHost":"mac""#))
		#expect(try JSONDecoder().decode(NodeInfo.self, from: test).testHostNodeID == "mac")
		let plain = try JSONEncoder().encode(NodeInfo(id: "m", name: "Studio", appVersion: "1"))
		#expect(!String(decoding: plain, as: UTF8.self).contains("testHost"))
	}

	@Test func oldJSONAndBadValuesDecodeAsPlainNodes() throws {
		for json in [#"{"id":"m","name":"Studio","appVersion":"1"}"#, #"{"id":"m","testHost":42}"#] {
			let info = try JSONDecoder().decode(NodeInfo.self, from: Data(json.utf8))
			#expect(info.testHostNodeID == nil && !info.isTestInstance)
		}
	}

	@Test func aTestInstanceIsAcceptedOnlyOnItsOwnMac() {
		let mac = NodeInfo(id: "mac", name: "Studio", appVersion: "1")
		let otherMac = NodeInfo(id: "other", name: "Laptop", appVersion: "1")
		let test = NodeInfo(id: "t1", name: "Studio", appVersion: "1", testHostNodeID: "mac")
		let sibling = NodeInfo(id: "t2", name: "Studio", appVersion: "1", testHostNodeID: "mac")
		let foreign = NodeInfo(id: "t3", name: "Laptop", appVersion: "1", testHostNodeID: "other")
		#expect(mac.accepts(test) && test.accepts(sibling))
		#expect(!otherMac.accepts(test) && !foreign.accepts(test) && !mac.accepts(foreign))
		// Plain nodes are accepted by everyone, test instances included.
		#expect(mac.accepts(otherMac) && foreign.accepts(mac))
	}

	@Test func anUnreadableHostIsNeverAccepted() {
		let unknown = NodeInfo(id: "t1", name: "Studio", appVersion: "1", testHostNodeID: "")
		let unknownSibling = NodeInfo(id: "t2", name: "Studio", appVersion: "1", testHostNodeID: "")
		#expect(!unknownSibling.accepts(unknown))
		#expect(!NodeInfo(id: "", name: "", appVersion: "1").accepts(unknown))
	}
}
