import Testing
@testable import QuadSessions

/// The sidebar's aggregate badge: needs-you beats running, counts, and its tooltip wording.
struct SessionAttentionTests {
	@Test func needsYouBeatsRunning() {
		#expect(SessionAttention([.running, .needsYou, .running, .needsYou, .paused]) == .needsYou(2))
		#expect(SessionAttention(needsYou: 1, running: 5) == .needsYou(1))
	}

	@Test func runningOnly() {
		#expect(SessionAttention([.running, .paused, .done, .running, .running]) == .running(3))
	}

	@Test func neither() {
		#expect(SessionAttention([.paused, .done]) == SessionAttention.none)
		#expect(SessionAttention([SessionBoardStatus]()) == SessionAttention.none)
		#expect(SessionAttention(needsYou: 0, running: 0) == SessionAttention.none)
	}

	@Test func summaries() {
		#expect(SessionAttention.needsYou(1).summary == "1 session needs you")
		#expect(SessionAttention.needsYou(3).summary == "3 sessions need you")
		#expect(SessionAttention.running(1).summary == "1 session running")
		#expect(SessionAttention.running(2).summary == "2 sessions running")
		#expect(SessionAttention.none.summary == nil)
	}
}
