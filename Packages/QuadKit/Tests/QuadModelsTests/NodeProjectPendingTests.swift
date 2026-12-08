import Foundation
import Testing
@testable import QuadModels

/// `NodeProject.pendingChanges`: optional on the wire, so older nodes' projects still decode and older nodes ignore it.
struct NodeProjectPendingTests {
	func decode(_ json: String) throws -> NodeProject {
		try NodeSnapshot.decoder().decode(NodeProject.self, from: Data(json.utf8))
	}

	@Test func decodesWithoutTheField() throws {
		let project = try decode(#"{"identity":"remote:github.com/o/r","displayName":"r","path":"/r"}"#)
		#expect(project.pendingChanges == nil)
		#expect(project.displayName == "r")
	}

	@Test func decodesTheField() throws {
		let project = try decode(#"{"identity":"remote:github.com/o/r","pendingChanges":{"uncommitted":true,"unpushed":3}}"#)
		#expect(project.pendingChanges == PendingChanges(hasUncommitted: true, unpushedCount: 3))
		let partial = try decode(#"{"identity":"x","pendingChanges":{"unpushed":"many","extra":1}}"#)
		#expect(partial.pendingChanges == PendingChanges())
		let broken = try decode(#"{"identity":"x","pendingChanges":"dirty"}"#)
		#expect(broken.pendingChanges == nil)
	}

	@Test func roundTripsInASnapshot() throws {
		var snapshot = NodeSnapshotTests.full
		snapshot.projects[0].pendingChanges = PendingChanges(hasUncommitted: true, unpushedCount: 2)
		let decoded = try NodeSnapshot.decode(snapshot.encoded())
		#expect(decoded == snapshot)
		#expect(decoded.version == NodeSnapshot.currentVersion)
		let unknown = try NodeSnapshot.decode(NodeSnapshotTests.full.encoded())
		#expect(unknown.projects[0].pendingChanges == nil)
		#expect(!String(decoding: try NodeSnapshotTests.full.encoded(), as: UTF8.self).contains("pendingChanges"))
	}
}
