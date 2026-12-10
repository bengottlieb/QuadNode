import Testing
import QuadModels
@testable import QuadSessions

/// What runs for an unresolved session, and the one-line reason the context menu shows.
struct SessionResolutionReasonTests {
	typealias Owner = SessionProcessStatus.Owner
	let terminal = Owner(app: .init(kind: "interactive", entrypoint: "cli"), pid: 1)

	func waiting(reason: String?, owner: Owner?) -> SessionProcessStatus {
		var status = SessionProcessStatus(phase: .waitingForYou, owner: owner)
		status.waitingReason = reason
		return status
	}

	@Test func activityFromStatus() {
		let session = Sample.session("a")
		#expect(SessionResolution.activity(session, status: SessionProcessStatus(phase: .inFlight)) == .turn)
		#expect(SessionResolution.activity(session, status: SessionProcessStatus(phase: .backgroundWork)) == .backgroundWork)
		#expect(SessionResolution.activity(session, status: waiting(reason: "permission prompt", owner: terminal)) == .waitingMidTurn)
		#expect(SessionResolution.activity(session, status: waiting(reason: "permission prompt", owner: nil)) == nil)
		#expect(SessionResolution.activity(Sample.session("a", ask: "Deploy?"), status: waiting(reason: "Deploy?", owner: terminal)) == nil)
		#expect(SessionResolution.activity(session, status: SessionProcessStatus(phase: .idle)) == nil)
	}

	@Test func resolutionKeepsTheActivity() {
		let resolution = SessionResolution(Sample.session("a"), isGivenUp: false, status: SessionProcessStatus(phase: .backgroundWork), changes: nil, carriesChanges: false)
		#expect(resolution.activity == .backgroundWork)
		#expect(resolution.isRunning)
		#expect(SessionResolution(isRunning: true).activity == .turn)
		#expect(SessionResolution(isRunning: false).activity == nil)
	}

	@Test func reasons() {
		#expect(SessionResolution.resolved.reason(in: "QuadNode") == nil)
		#expect(SessionResolution(activity: .turn).reason(in: "QuadNode") == "Unresolved: still running")
		#expect(SessionResolution(activity: .backgroundWork).reason(in: nil) == "Unresolved: background task running")
		#expect(SessionResolution(activity: .waitingMidTurn).reason(in: nil) == "Unresolved: waiting for you mid-turn")
		#expect(SessionResolution(changes: PendingChanges(hasUncommitted: true)).reason(in: "QuadNode") == "Unresolved: uncommitted changes in QuadNode")
		#expect(SessionResolution(changes: PendingChanges(unpushedCount: 2)).reason(in: "QuadNode") == "Unresolved: 2 unpushed commits in QuadNode")
		#expect(SessionResolution(changes: PendingChanges(hasUncommitted: true)).reason(in: "") == "Unresolved: uncommitted changes")
		#expect(SessionResolution(activity: .turn, changes: PendingChanges(hasUncommitted: true, unpushedCount: 1)).reason(in: "QuadNode") == "Unresolved: still running, uncommitted changes and 1 unpushed commit in QuadNode")
	}

	@Test func explanationNamesTheActivity() {
		#expect(SessionResolution(activity: .backgroundWork).explanation == "Unresolved: this session still has background work running.")
		#expect(SessionResolution(activity: .waitingMidTurn).explanation == "Unresolved: this session is waiting for you mid-turn.")
	}
}
