import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// `SessionFilter.nodeID`: only that node's sessions, AND-ed with the collection, tags and search.
struct SessionNodeFilterTests {
	private func remote(_ id: String, node: String) -> SessionSummary {
		RemoteSession.summaries(from: [RemoteSample.node(node, name: node.capitalized, sessions: [RemoteSample.session(id)])], now: Sample.now)[0]
	}

	private func matches(_ filter: SessionFilter, _ session: SessionSummary, tags: Set<String> = []) -> Bool {
		filter.matches(session, metadata: SessionMetadata(tags: tags), activity: .idle, now: Sample.now)
	}

	@Test func matchesOnlyThatNodesSessions() {
		let filter = SessionFilter(nodeID: "studio")
		#expect(!filter.isEmpty)
		#expect(SessionFilter().isEmpty)
		#expect(matches(filter, remote("a", node: "studio")))
		#expect(!matches(filter, remote("b", node: "laptop")))
		#expect(!matches(filter, Sample.session("local")))
	}

	@Test func isAndedWithCollectionTagsAndSearch() {
		let session = remote("a", node: "studio")
		#expect(matches(SessionFilter(collection: .active, tags: ["x"], nodeID: "studio"), session, tags: ["x"]))
		#expect(!matches(SessionFilter(collection: .active, tags: ["x"], nodeID: "studio"), session))
		#expect(!matches(SessionFilter(collection: .done, nodeID: "studio"), session))
		#expect(matches(SessionFilter(searchText: "Remote a", nodeID: "studio"), session))
		#expect(!matches(SessionFilter(searchText: "nothing", nodeID: "studio"), session))
	}
}
