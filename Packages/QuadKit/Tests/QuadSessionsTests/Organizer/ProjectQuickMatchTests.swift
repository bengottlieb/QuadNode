import Foundation
import Testing
@testable import QuadSessions

struct ProjectQuickMatchTests {
	private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

	private func candidate(_ name: String, minutes: Double = 0) -> ProjectQuickMatch.Candidate {
		ProjectQuickMatch.Candidate(key: .repo("/r/\(name)"), newest: now - minutes * 60, count: 1)
	}

	private func names(_ query: String, _ candidates: [ProjectQuickMatch.Candidate]) -> [String] {
		ProjectQuickMatch.matches(query, in: candidates).map(\.key.displayName)
	}

	@Test func matchesScatteredSubsequencesOnly() {
		let candidates = [candidate("QuadNode"), candidate("Website"), candidate("Notes")]
		#expect(names("qn", candidates) == ["QuadNode"])
		#expect(names("qdnd", candidates) == ["QuadNode"])
		#expect(names("nq", candidates).isEmpty)
		#expect(names("quadx", candidates).isEmpty)
	}

	@Test func ignoresCaseAndDiacritics() {
		let candidates = [candidate("Café Menu"), candidate("QuadNode")]
		#expect(names("cafe", candidates) == ["Café Menu"])
		#expect(names("CAFÉ", candidates) == ["Café Menu"])
		#expect(names("QUADNODE", candidates) == ["QuadNode"])
		#expect(names("  quad ", candidates) == ["QuadNode"])
	}

	@Test func ranksExactThenPrefixThenSubstringThenScattered() {
		// Recency would order them the other way round.
		let candidates = [candidate("xNxOxDxE", minutes: 0), candidate("MyNode", minutes: 1), candidate("NodeKit", minutes: 2), candidate("Node", minutes: 3)]
		#expect(names("node", candidates) == ["Node", "NodeKit", "MyNode", "xNxOxDxE"])
	}

	@Test func breaksTiesByNewestSession() {
		let candidates = [candidate("AppOld", minutes: 30), candidate("AppNew", minutes: 5), candidate("AppMid", minutes: 10)]
		#expect(names("app", candidates) == ["AppNew", "AppMid", "AppOld"])
	}

	@Test func emptyQueryListsEverythingNewestFirst() {
		let candidates = [candidate("B", minutes: 20), candidate("A", minutes: 5), candidate("C", minutes: 60)]
		#expect(names("", candidates) == ["A", "B", "C"])
		#expect(names("   ", candidates) == ["A", "B", "C"])
	}
}
