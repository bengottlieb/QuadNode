import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// What a stored session row's caption may leave out when narrow, and where it still says so.
@MainActor struct SessionRowCaptionTests {
	@Test func extrasWordsListHiddenArchivedAndMoved() {
		var session = SessionSummary(id: "a", fileURL: URL(filePath: "/dev/null"), modified: .now)
		var metadata = SessionMetadata()
		#expect(SessionRowExtras.words(session: session, metadata: metadata, details: SessionRowDetails()).isEmpty)

		session.isArchived = true
		metadata.isHidden = true
		let details = SessionRowDetails(movedTo: "Studio")
		#expect(SessionRowExtras.words(session: session, metadata: metadata, details: details) == ["Hidden", "Archived", "Moved to Studio"])
	}
}
