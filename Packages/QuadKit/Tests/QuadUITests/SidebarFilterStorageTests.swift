import Testing
import QuadSessions
@testable import QuadUI

/// The persisted sidebar filter: round trip, no search text, tolerance of old or broken data.
struct SidebarFilterStorageTests {
	@Test func roundTripsCollectionAndTagsButNotSearchText() {
		let filter = SessionFilter(collection: .expensive, tags: ["ui", "bug"], searchText: "fix")
		let restored = SidebarFilterStorage(stored: SidebarFilterStorage(filter).stored).filter
		#expect(restored == SessionFilter(collection: .expensive, tags: ["ui", "bug"]))
	}

	@Test func roundTripsTaggedCollections() {
		let filter = SessionFilter(collection: .tagged("ui"))
		#expect(SidebarFilterStorage(stored: SidebarFilterStorage(filter).stored).filter == filter)
	}

	@Test func emptyAndGarbageDecodeToTheEmptyFilter() {
		#expect(SidebarFilterStorage(stored: "").filter == SessionFilter())
		#expect(SidebarFilterStorage(stored: "not json").filter == SessionFilter())
		#expect(SidebarFilterStorage(stored: #"{"collection":5,"tags":"x"}"#).filter == SessionFilter())
	}

	@Test func unknownCollectionsAreDroppedAndTagsKept() {
		let restored = SidebarFilterStorage(stored: #"{"collection":"Future Thing","tags":["gone"],"extra":1}"#).filter
		#expect(restored == SessionFilter(tags: ["gone"]))
	}
}
