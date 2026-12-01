import Foundation
import Testing
@testable import QuadSessions

/// An unanswered ask on a session archived in the desktop app doesn't need you; a live process waiting still does.
struct ArchivedAskTests {
	private let now = Sample.now

	private func archived(_ id: String, minutes: Double = 60, owner: String? = nil, ask: String? = "Deploy?") -> SessionSummary {
		var session = Sample.session(id, minutes: minutes, owner: owner, ask: ask)
		session.isArchived = true
		return session
	}

	@Test func archivedAskIsNotNeedsYou() {
		let session = archived("a")
		#expect(!session.waitsOnAsk(activity: .idle, now: now))
		#expect(SessionStatusRules.inactive(session, now: now).phase == .inactive)
		#expect(SessionBoardStatus(session, metadata: SessionMetadata(), activity: .idle, now: now) == .paused)
		#expect(!SmartCollection.needsYou.matches(session, metadata: SessionMetadata(), activity: .idle, now: now))
		#expect(SessionPhase(archived("i", owner: "idle"), activity: .idle, now: now) == .idle)
	}

	@Test func unarchivedAskStillNeedsYou() {
		let session = Sample.session("a", minutes: 60, ask: "Deploy?")
		#expect(SessionStatusRules.inactive(session, now: now).phase == .waitingForYou)
		#expect(SmartCollection.needsYou.matches(session, metadata: SessionMetadata(), activity: .idle, now: now))
	}

	@Test func archivedLiveWaitingStillNeedsYou() {
		let session = archived("w", owner: "waiting", ask: nil)
		#expect(SessionPhase(session, activity: .idle, now: now) == .waitingForYou)
		#expect(SessionBoardStatus(session, metadata: SessionMetadata(), activity: .idle, now: now) == .needsYou)
	}
}
