import Foundation
import QuadSessions
import Testing
@testable import QuadUI

/// Ben's rules for "Follow Live Sessions": a live session shown is never taken away; once it isn't live, another live
/// one replaces it; with none live nothing moves. Live includes waiting for you, and a waiting session wins.
struct LiveSessionFollowTests {
	private typealias Candidate = LiveSessionFollow.Candidate
	private let earlier = Date(timeIntervalSince1970: 1_000)
	private let later = Date(timeIntervalSince1970: 2_000)

	@Test func aLiveSessionShownStaysShownEvenWhenAnotherStarts() {
		let shown = Candidate(id: "a", phase: .inFlight, turnStartedAt: earlier)
		let newer = Candidate(id: "b", phase: .inFlight, turnStartedAt: later)
		#expect(LiveSessionFollow.target(current: shown, among: [shown, newer]) == nil)
	}

	@Test func whenTheShownSessionEndsAnotherLiveOneTakesOver() {
		let ended = Candidate(id: "a", phase: .idle, turnStartedAt: later)
		let other = Candidate(id: "b", phase: .backgroundWork, turnStartedAt: earlier)
		#expect(LiveSessionFollow.target(current: ended, among: [ended, other]) == "b")
	}

	@Test func whenTheShownSessionEndsAndNothingElseIsLiveItStays() {
		let ended = Candidate(id: "a", phase: .idle, turnStartedAt: later)
		let closed = Candidate(id: "b", phase: .inactive, turnStartedAt: earlier)
		#expect(LiveSessionFollow.target(current: ended, among: [ended, closed]) == nil)
	}

	@Test func aSessionStartingWhileAQuietOneIsShownTakesOver() {
		let quiet = Candidate(id: "a", phase: .inactive)
		let started = Candidate(id: "b", phase: .inFlight, turnStartedAt: later)
		#expect(LiveSessionFollow.target(current: quiet, among: [quiet, started]) == "b")
		#expect(LiveSessionFollow.target(current: nil, among: [quiet, started]) == "b")
	}

	@Test func waitingForYouWinsThenTheLatestTurn() {
		let quiet = Candidate(id: "a", phase: .idle)
		let working = Candidate(id: "b", phase: .inFlight, turnStartedAt: later)
		let waiting = Candidate(id: "c", phase: .waitingForYou, turnStartedAt: earlier)
		let older = Candidate(id: "d", phase: .inFlight, turnStartedAt: earlier)
		#expect(LiveSessionFollow.target(current: quiet, among: [working, waiting, older]) == "c")
		#expect(LiveSessionFollow.target(current: quiet, among: [older, working]) == "b")
	}

	@Test func waitingForYouCountsAsLiveForTheShownSession() {
		let waiting = Candidate(id: "a", phase: .waitingForYou, turnStartedAt: earlier)
		let working = Candidate(id: "b", phase: .inFlight, turnStartedAt: later)
		#expect(LiveSessionFollow.target(current: waiting, among: [waiting, working]) == nil)
	}
}
