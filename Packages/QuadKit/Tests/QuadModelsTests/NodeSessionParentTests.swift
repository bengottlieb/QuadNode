import Foundation
import Testing
@testable import QuadModels

/// `NodeSession.parentID`: optional on the wire, so older nodes' sessions still decode and older nodes ignore it.
struct NodeSessionParentTests {
	func decode(_ json: String) throws -> NodeSession {
		try NodeSnapshot.decoder().decode(NodeSession.self, from: Data(json.utf8))
	}

	@Test func decodesWithAndWithoutTheField() throws {
		let base = #""id":"s","modified":"2027-01-15T08:00:00Z","project":"scratch""#
		#expect(try decode("{\(base)}").parentID == nil)
		#expect(try decode(#"{\#(base),"parentID":"p"}"#).parentID == "p")
		#expect(try decode(#"{\#(base),"parentID":7}"#).parentID == nil)
	}

	@Test func roundTripsInASnapshot() throws {
		var snapshot = NodeSnapshotTests.full
		snapshot.sessions[0].parentID = "parent"
		let decoded = try NodeSnapshot.decode(snapshot.encoded())
		#expect(decoded == snapshot)
		#expect(decoded.sessions[0].parentID == "parent")
		#expect(!String(decoding: try NodeSnapshotTests.full.encoded(), as: UTF8.self).contains("parentID"))
	}
}
