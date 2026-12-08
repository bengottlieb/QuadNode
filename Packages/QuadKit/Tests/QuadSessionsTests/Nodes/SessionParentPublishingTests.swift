import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// A session's parent travels in its node snapshot and comes back as the parent's listing id on another node, so both
/// nodes nest it the same way.
struct SessionParentPublishingTests {
	@Test func theSnapshotCarriesTheParent() {
		var child = Sample.session("child", minutes: 1)
		child.parentID = "parent"
		let snapshot = NodeSnapshot(node: NodeInfo(id: "n", name: "Studio", appVersion: "1.0"), sessions: [child, Sample.session("parent", minutes: 2)], status: { _ in SessionProcessStatus(phase: .inactive) }, project: NodeSnapshotBuildingTests.project, now: Sample.now)
		#expect(snapshot.sessions.map(\.parentID) == ["parent", nil])
	}

	@Test func aRemoteSessionsParentIsItsListingIdAndNests() {
		var child = RemoteSample.session("child", minutes: 1)
		child.parentID = "parent"
		let summaries = RemoteSession.summaries(from: [RemoteSample.node(sessions: [child, RemoteSample.session("parent", minutes: 2)])], now: Sample.now)
		#expect(summaries[0].parentID == RemoteSession.listingID(nodeID: "studio", sessionID: "parent"))
		#expect(summaries[1].parentID == nil)
		let rows = SessionNesting.rows(summaries)
		#expect(rows.map(\.session.rawID) == ["parent", "child"] && rows.map(\.depth) == [0, 1])
	}
}
