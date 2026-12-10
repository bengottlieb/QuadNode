import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// Resolved and unresolved sessions: what counts as running, which session carries a working copy's changes, the
/// Unresolved collection and the summaries.
struct SessionResolutionTests {
	typealias Owner = SessionProcessStatus.Owner
	let dirty = PendingChanges(hasUncommitted: true)

	func resolution(_ session: SessionSummary, _ status: SessionProcessStatus = SessionProcessStatus(phase: .inactive), changes: PendingChanges? = nil, carries: Bool = true, givenUp: Bool = false) -> SessionResolution {
		SessionResolution(session, isGivenUp: givenUp, status: status, changes: changes, carriesChanges: carries)
	}

	func waiting(reason: String?, owner: Owner?) -> SessionProcessStatus {
		var status = SessionProcessStatus(phase: .waitingForYou, owner: owner)
		status.waitingReason = reason
		return status
	}

	@Test func runningIsUnresolved() {
		#expect(resolution(Sample.session("a"), SessionProcessStatus(phase: .inFlight)) == SessionResolution(isRunning: true))
		#expect(resolution(Sample.session("a"), SessionProcessStatus(phase: .backgroundWork)).isUnresolved)
		#expect(!resolution(Sample.session("a"), SessionProcessStatus(phase: .idle)).isUnresolved)
		#expect(!resolution(Sample.session("a"), SessionProcessStatus(phase: .stale)).isUnresolved)
	}

	@Test func waitingMidTurnWithAnOwnerIsRunning() {
		let terminal = Owner(app: .init(kind: "interactive", entrypoint: "cli"), pid: 1)
		#expect(resolution(Sample.session("a"), waiting(reason: "permission prompt", owner: terminal)).isRunning)
		#expect(resolution(Sample.session("a", ask: "Deploy?"), waiting(reason: "permission prompt", owner: terminal)).isRunning)
		// An idle owner sitting on an unanswered turn-ending ask isn't running.
		#expect(!resolution(Sample.session("a", ask: "Deploy?"), waiting(reason: "Deploy?", owner: terminal)).isRunning)
	}

	@Test func unansweredAskWithNoProcessAndCleanIsResolved() {
		let session = Sample.session("a", minutes: 10, ask: "Deploy?")
		#expect(SessionStatusRules.inactive(session, now: Sample.now).phase == .waitingForYou)
		#expect(resolution(session, SessionStatusRules.inactive(session, now: Sample.now), changes: PendingChanges()) == .resolved)
	}

	@Test func changesCountOnlyForTheCarrier() {
		#expect(resolution(Sample.session("a"), changes: dirty) == SessionResolution(changes: dirty))
		#expect(resolution(Sample.session("a"), changes: dirty, carries: false) == .resolved)
		#expect(resolution(Sample.session("a"), changes: PendingChanges()) == .resolved)
		#expect(resolution(Sample.session("a"), changes: nil) == .resolved)
		#expect(SessionResolution(changes: PendingChanges()).changes == nil)
	}

	@Test func archivedHiddenAndGivenUpAreNeverUnresolved() {
		var archived = Sample.session("a")
		archived.isArchived = true
		var hidden = Sample.session("h")
		hidden.isHidden = true
		let running = SessionProcessStatus(phase: .inFlight)
		#expect(resolution(archived, running, changes: dirty) == .resolved)
		#expect(resolution(hidden, running, changes: dirty) == .resolved)
		#expect(resolution(Sample.session("g"), running, changes: dirty, givenUp: true) == .resolved)
		#expect(!SessionResolution.isCandidate(archived, isGivenUp: false))
		#expect(SessionResolution.isCandidate(Sample.session("b"), isGivenUp: false))
	}

	@Test func newestCandidatePerWorkingCopyCarries() {
		let sessions = [Sample.session("old", minutes: 30), Sample.session("new", minutes: 5), Sample.session("other", cwd: "/r/Web", minutes: 40), Sample.session("none", cwd: nil)]
		let carriers = SessionResolution.carriers(of: sessions) { $0.cwd }
		#expect(carriers == ["new", "other"])
	}

	@Test func archivedOrHiddenNewerSessionDoesNotTakeTheRole() {
		var archived = Sample.session("archived", minutes: 1)
		archived.isArchived = true
		var hidden = Sample.session("hidden", minutes: 2)
		hidden.isHidden = true
		let sessions = [archived, hidden, Sample.session("next", minutes: 10), Sample.session("oldest", minutes: 20)]
		let candidates = sessions.filter { SessionResolution.isCandidate($0, isGivenUp: false) }
		#expect(SessionResolution.carriers(of: candidates) { $0.cwd } == ["next"])
	}

	@Test func remoteSessionsAreKeyedByNodeAndProject() {
		let project = NodeProject(identity: .remote("github.com/o/app"), displayName: "App", path: "/Users/them/App")
		func remote(_ node: String) -> SessionSummary {
			let session = NodeSession(id: "s", rawID: "s", provider: "claude", modified: Sample.now, project: project.id, phase: "inactive")
			return SessionSummary(remote: RemoteSession(node: NodeInfo(id: node, name: node, appVersion: "1"), isConnected: true, receivedAt: Sample.now, session: session, project: project))
		}
		#expect(SessionResolution.workingCopyKey(remote("studio"), root: "/Users/them/App") == "node studio \(project.id)")
		#expect(SessionResolution.workingCopyKey(remote("studio"), root: nil) != SessionResolution.workingCopyKey(remote("laptop"), root: nil))
		#expect(SessionResolution.workingCopyKey(Sample.session("a"), root: "/r/App") == "local /r/App")
		#expect(SessionResolution.workingCopyKey(Sample.session("a"), root: nil) == nil)
	}

	@Test func summaries() {
		#expect(SessionResolution.resolved.summary == nil)
		#expect(SessionResolution(isRunning: true).summary == "Unresolved: still running")
		#expect(SessionResolution(changes: PendingChanges(hasUncommitted: true, unpushedCount: 2)).summary == "Unresolved: uncommitted changes and 2 unpushed commits")
		#expect(SessionResolution(changes: PendingChanges(unpushedCount: 1)).summary == "Unresolved: 1 unpushed commit")
		#expect(SessionResolution(isRunning: true, changes: dirty).summary == "Unresolved: still running, uncommitted changes")
	}

	@Test func unresolvedCollection() {
		#expect(SmartCollection.builtIn.firstIndex(of: .unresolved) == SmartCollection.builtIn.firstIndex(of: .pendingChanges).map { $0 + 1 })
		#expect(SmartCollection.unresolved.id == "Unresolved")
		#expect(SmartCollection.unresolved.symbolName == SessionResolution.symbolName)
		let sessions = [Sample.session("running"), Sample.session("dirty"), Sample.session("done"), Sample.session("hidden")]
		let resolutions = ["running": SessionResolution(isRunning: true), "dirty": SessionResolution(changes: dirty), "hidden": SessionResolution(isRunning: true)]
		let listed = SessionFilter(collection: .unresolved).apply(to: sessions, now: Sample.now, metadata: { SessionMetadata(isHidden: $0.id == "hidden") }, activity: { _ in .idle }, resolution: { resolutions[$0.id] })
		#expect(listed.map(\.id) == ["running", "dirty"])
		#expect(!SessionFilter(collection: .unresolved).matches(Sample.session("a"), metadata: SessionMetadata(), activity: .idle))
	}
}
