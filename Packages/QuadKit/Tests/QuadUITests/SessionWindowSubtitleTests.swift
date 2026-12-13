import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// A session screen's subtitle: where it is, then its state.
struct SessionWindowSubtitleTests {
	@Test func joinsLocationAndState() {
		#expect(StatusText.windowSubtitle("~/Projects/QuadNode", status: "Paused") == "~/Projects/QuadNode · Paused")
		#expect(StatusText.windowSubtitle("", status: "Done") == "Done")
		#expect(StatusText.windowSubtitle("Studio", status: "") == "Studio")
	}

	@Test func nothingRunningShowsTheLane() {
		#expect(StatusText.windowStatus(nil, lane: .done, now: .now) == SessionBoardStatus.done.displayName)
		#expect(StatusText.windowStatus(nil, lane: .needsYou, now: .now) == SessionBoardStatus.needsYou.displayName)
	}
}
