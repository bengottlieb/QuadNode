import Foundation
import Nearby
import QuadModels
import Testing
@testable import QuadLink

struct NodeSnapshotFittingTests {
	/// `count` sessions with 2 KB titles, newest first, each in its own project.
	private func large(_ count: Int = 100) -> NodeSnapshot {
		var snapshot = LinkSample.snapshot(sessions: (0..<count).map { "s\($0)" })
		snapshot.projects = (0..<count).map { NodeProject(identity: .folder("p\($0)"), displayName: "p\($0)", path: "/p\($0)") }
		for index in snapshot.sessions.indices {
			snapshot.sessions[index].project = ProjectIdentity.folder("p\(index)").id
			snapshot.sessions[index].title = String(repeating: "t", count: 2_000)
		}
		return snapshot
	}

	@Test func smallSnapshotIsUnchanged() throws {
		let snapshot = LinkSample.snapshot()
		#expect(try snapshot.encodedForNearby() == snapshot.encoded())
	}

	@Test func largeSnapshotKeepsTheNewestSessionsAndTheirProjects() throws {
		let snapshot = large()
		let data = try snapshot.encoded { $0.count <= 50_000 }
		#expect(data.count <= 50_000)
		let fitted = try NodeSnapshot.decode(data)
		#expect(!fitted.sessions.isEmpty)
		#expect(fitted.sessions.map(\.id) == Array(snapshot.sessions.map(\.id).prefix(fitted.sessions.count)))
		#expect(fitted.projects.map(\.id) == fitted.sessions.map(\.project))
	}

	/// About 2.4 MB of sessions comes down to a message that fits in one Nearby frame (1 MiB), envelope included.
	@Test func oversizedSnapshotFitsNearbysFrame() throws {
		let snapshot = large(1_200)
		#expect(try Data(nearbyMessage: NodeSnapshotMessage(snapshot: snapshot.encoded())).count > 1 << 20)
		let data = try snapshot.encodedForNearby()
		let wire = try Data(nearbyMessage: NodeSnapshotMessage(snapshot: data)).count
		#expect(wire <= NodeSnapshotMessage.wireByteBudget && wire < 1 << 20)
		#expect(try NodeSnapshot.decode(data).sessions.count >= 150)
	}

	/// The same snapshot comes down to bytes that leave room in a CloudKit record (1 MB).
	@Test func oversizedSnapshotFitsACloudRecord() throws {
		let snapshot = large(1_200)
		#expect(try snapshot.encodedForCloud().count <= NodeCloudRecord.snapshotByteBudget)
		#expect(try NodeSnapshot.decode(snapshot.encodedForCloud()).sessions.count >= 300)
		#expect(try LinkSample.snapshot().encodedForCloud() == LinkSample.snapshot().encoded())
	}
}
