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
		let active = SessionFilter(collection: .active)
		#expect(SidebarFilterStorage(stored: "").filter == active)
		#expect(SidebarFilterStorage(stored: "not json").filter == active)
		#expect(SidebarFilterStorage(stored: #"{"collection":5,"tags":"x"}"#).filter == active)
	}

	@Test func missingOrLegacyNilCollectionIsActive() {
		#expect(SidebarFilterStorage(stored: #"{"tags":["ui"]}"#).filter == SessionFilter(collection: .active, tags: ["ui"]))
		#expect(SidebarFilterStorage(stored: #"{"collection":null,"tags":[]}"#).filter == SessionFilter(collection: .active))
	}

	@Test func explicitAllRoundTrips() {
		let all = SessionFilter(collection: nil, tags: ["ui"])
		#expect(SidebarFilterStorage(stored: SidebarFilterStorage(all).stored).filter == all)
		#expect(SidebarFilterStorage(stored: SidebarFilterStorage(SessionFilter(collection: .active)).stored).filter.collection == .active)
	}

	@Test func unknownCollectionsAreDroppedAndTagsKept() {
		let restored = SidebarFilterStorage(stored: #"{"collection":"Future Thing","tags":["gone"],"extra":1}"#).filter
		#expect(restored == SessionFilter(collection: .active, tags: ["gone"]))
	}

	@Test func roundTripsLocalOnly() {
		let filter = SessionFilter(collection: .done, tags: ["ui"], nodeID: "studio", isLocalOnly: true)
		#expect(SidebarFilterStorage(stored: SidebarFilterStorage(filter).stored).filter == SessionFilter(collection: .done, tags: ["ui"], isLocalOnly: true))
	}

	@Test func storedValueWithoutLocalOnlyIsAllMacs() {
		let stored = #"{"collection":"all","tags":["ui"],"showsAutomationSessions":true}"#
		#expect(SidebarFilterStorage(stored: stored).filter == SessionFilter(collection: nil, tags: ["ui"]))
	}
}
