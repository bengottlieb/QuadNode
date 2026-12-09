import Foundation
import Testing
@testable import QuadModels

/// `NodeInfo.isRemoteClient` goes on the wire only when true, so Macs' snapshots are unchanged and older builds see
/// nothing new; a snapshot without it is a Mac.
struct NodeInfoRemoteClientTests {
	@Test func sentOnlyForRemoteClients() throws {
		let mac = String(decoding: try JSONEncoder().encode(NodeInfo(id: "m", name: "Studio", appVersion: "1")), as: UTF8.self)
		#expect(!mac.contains("remoteClient"))
		let phone = try JSONEncoder().encode(NodeInfo(id: "p", name: "Duo", appVersion: "1", isRemoteClient: true))
		#expect(String(decoding: phone, as: UTF8.self).contains(#""remoteClient":true"#))
		#expect(try JSONDecoder().decode(NodeInfo.self, from: phone).isRemoteClient)
	}

	@Test func aNodeWithoutTheFlagIsAMac() throws {
		let info = try JSONDecoder().decode(NodeInfo.self, from: Data(#"{"id":"m","name":"Studio","appVersion":"1","color":"teal"}"#.utf8))
		#expect(!info.isRemoteClient)
		#expect(info.color == .teal)
	}

	@Test func aRemoteClientIsNeverListed() {
		var snapshot = NodeSnapshot(node: NodeInfo(id: "p", name: "Duo", appVersion: "1", isRemoteClient: true), generatedAt: .now, projects: [], sessions: [])
		#expect(!RemoteNode(snapshot: snapshot, receivedAt: .now, source: .nearby, isConnected: true).isListed())
		snapshot.node.isRemoteClient = false
		#expect(RemoteNode(snapshot: snapshot, receivedAt: .now, source: .nearby, isConnected: true).isListed())
	}
}
