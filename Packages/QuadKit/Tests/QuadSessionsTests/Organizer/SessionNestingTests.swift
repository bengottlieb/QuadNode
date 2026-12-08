import Foundation
import Testing
@testable import QuadSessions

/// `SessionNesting`: children right after their parent, one level deeper; orphans and cycles stay top level.
struct SessionNestingTests {
	func sessions(_ pairs: [(String, String?)]) -> [SessionSummary] {
		pairs.map { id, parent in
			var session = Sample.session(id)
			session.parentID = parent
			return session
		}
	}

	func layout(_ pairs: [(String, String?)]) -> [String] {
		SessionNesting.rows(sessions(pairs)).map { String(repeating: ">", count: $0.depth) + $0.id }
	}

	@Test func keepsAListWithoutParentsAsItIs() {
		#expect(layout([("a", nil), ("b", nil), ("c", nil)]) == ["a", "b", "c"])
	}

	@Test func placesChildrenAfterTheirParentInListOrder() {
		#expect(layout([("c2", "p"), ("x", nil), ("p", nil), ("c1", "p"), ("y", nil)]) == ["x", "p", ">c2", ">c1", "y"])
	}

	@Test func nestsGrandchildrenFurther() {
		#expect(layout([("g", "c"), ("c", "p"), ("p", nil), ("other", nil)]) == ["p", ">c", ">>g", "other"])
	}

	@Test func aChildWhoseParentIsNotListedStaysTopLevel() {
		#expect(layout([("a", nil), ("orphan", "gone"), ("b", nil)]) == ["a", "orphan", "b"])
	}

	@Test func cyclesAndSelfParentsDoNotLoopOrDropRows() {
		#expect(layout([("self", "self"), ("a", "b"), ("b", "a"), ("c", "a")]) == ["self", "a", ">b", ">c"])
		#expect(layout([("c", "a"), ("a", "b"), ("b", "a")]) == ["c", "a", ">b"])
	}

	@Test func takesAnyParentLookup() {
		let rows = SessionNesting.rows(sessions([("a", nil), ("b", nil)])) { $0.id == "a" ? "b" : nil }
		#expect(rows.map(\.id) == ["b", "a"] && rows.map(\.depth) == [0, 1])
	}
}
