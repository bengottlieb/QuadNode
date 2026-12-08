import Foundation
import Testing
@testable import QuadSessions

/// `SessionMetadata.movedIn` in organizer.json.
@MainActor struct SessionMovedInTests {
	@Test func roundTripsThroughTheFileAndIsWorthStoring() throws {
		let directory = FileManager.default.temporaryDirectory.appending(path: "MovedIn-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: directory) }
		let movedIn = SessionMetadata.MovedIn(fromNodeID: "studio", fromNodeName: "Studio", workingDirectory: "/Users/me/App", movedAt: Date(timeIntervalSince1970: 1_800_000_000))
		let store = SessionMetadataStore(directory: directory)
		store.setMovedIn(movedIn, for: "s")
		#expect(!store.metadata(for: "s").isEmpty)
		#expect(SessionMetadataStore(directory: directory).metadata(for: "s").movedIn == movedIn)
		store.setMovedIn(nil, for: "s")
		#expect(store.entries["s"] == nil)
	}
}
