import Foundation
import Testing
@testable import QuadModels

/// `NodeInfo.color` on the wire: round-trips, left out when nil, and a missing or unknown name is nil, never a throw.
struct NodeColorTests {
	private func decode(_ json: String) throws -> NodeInfo {
		try JSONDecoder().decode(NodeInfo.self, from: Data(json.utf8))
	}

	@Test func roundTripsEveryColor() throws {
		for color in NodeColor.allCases {
			let node = NodeInfo(id: "n", name: "Studio", appVersion: "1.0", color: color)
			#expect(try NodeSnapshot.decode(NodeSnapshot(node: node, generatedAt: .now, projects: [], sessions: []).encoded()).node == node)
		}
	}

	@Test func noColorLeavesTheKeyOut() throws {
		let bytes = try JSONEncoder().encode(NodeInfo(id: "n", name: "Studio", appVersion: "1.0"))
		#expect(!String(decoding: bytes, as: UTF8.self).contains("color"))
		let colored = try JSONEncoder().encode(NodeInfo(id: "n", name: "Studio", appVersion: "1.0", color: .mint))
		#expect(String(decoding: colored, as: UTF8.self).contains(#""color":"mint""#))
	}

	@Test func missingOrUnknownColorIsNil() throws {
		#expect(try decode(#"{"id":"n","name":"Studio","appVersion":"1.0"}"#).color == nil)
		#expect(try decode(#"{"id":"n","name":"Studio","appVersion":"1.0","color":"chartreuse"}"#).color == nil)
		#expect(try decode(#"{"id":"n","color":42}"#).color == nil)
		#expect(try decode(#"{"id":"n","color":"orange"}"#).color == .orange)
	}
}
