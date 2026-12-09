import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// `SessionFilter.isLocalOnly`: only this Mac's sessions, AND-ed with the collection, tags and search.
struct SessionLocalOnlyFilterTests {
	private let remote = RemoteSession.summaries(from: [RemoteSample.node("studio", name: "Studio", sessions: [RemoteSample.session("a")])], now: Sample.now)[0]

	private func matches(_ filter: SessionFilter, _ session: SessionSummary, tags: Set<String> = []) -> Bool {
		filter.matches(session, metadata: SessionMetadata(tags: tags), activity: .idle, now: Sample.now)
	}

	@Test func keepsLocalAndDropsRemoteSessions() {
		let filter = SessionFilter(isLocalOnly: true)
		#expect(!filter.isEmpty)
		#expect(matches(filter, Sample.session("local")))
		#expect(!matches(filter, remote))
		#expect(matches(SessionFilter(), remote))
	}

	@Test func isAndedWithCollectionTagsAndSearch() {
		let local = Sample.session("local")
		#expect(matches(SessionFilter(tags: ["x"], isLocalOnly: true), local, tags: ["x"]))
		#expect(!matches(SessionFilter(tags: ["x"], isLocalOnly: true), local))
		#expect(!matches(SessionFilter(collection: .tagged("x"), isLocalOnly: true), local))
		#expect(!matches(SessionFilter(searchText: "nothing matches this", isLocalOnly: true), local))
	}

	@Test func applyFiltersRatherThanShortCircuiting() {
		let local = Sample.session("local")
		let kept = SessionFilter(isLocalOnly: true).apply(to: [local, remote], now: Sample.now, metadata: { _ in SessionMetadata() }, activity: { _ in .idle })
		#expect(kept.map(\.id) == [local.id])
	}
}
