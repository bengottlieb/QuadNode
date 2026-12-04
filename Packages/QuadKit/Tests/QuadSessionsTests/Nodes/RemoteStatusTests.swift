import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// A remote session's status from what its node published: live while connected, never working or needing you while not.
struct RemoteStatusTests {
	private func status(_ session: NodeSession, connected: Bool = true, hidden: Bool = false) throws -> SessionProcessStatus {
		SessionProcessStatus(remote: try #require(RemoteSample.summary(session, connected: connected).remote), isHidden: hidden)
	}

	@Test(arguments: SessionPhase.allCases) func connectedNodeKeepsEachPhase(_ phase: SessionPhase) throws {
		#expect(try status(RemoteSample.session("a", phase: phase)).phase == phase)
	}

	@Test func mapsPublishedFieldsWithoutLocalOnes() throws {
		var published = RemoteSample.session("a", phase: .waitingForYou)
		published.waitingReason = "permission prompt"
		published.ownerApp = "desktop"
		published.activity = "Bash: Run tests: all of them"
		published.turnStartedAt = Sample.now - 30
		published.lastActivityAt = Sample.now - 2
		published.model = "opus"
		published.contextTokens = 1234
		published.costUSD = 1.5
		published.subagentCount = 2
		published.backgroundTaskCount = 1
		let status = try status(published)
		#expect(status.waitingReason == "permission prompt" && status.owner?.app == .desktop && status.owner?.pid == nil)
		#expect(status.current == .tools([.init(id: "activity", name: "Bash", summary: "Run tests: all of them")]))
		#expect(status.turnStartedAt == Sample.now - 30 && status.lastActivityAt == Sample.now - 2)
		#expect(status.model == "opus" && status.contextTokens == 1234 && status.costUSD == 1.5)
		#expect(status.subagents.count == 2 && status.backgroundTasks.count == 1)
		#expect(!status.canTakeOver && status.processes.isEmpty && status.cpuPercent == nil && status.staleOwner == nil)
	}

	@Test func unknownPhaseAndAppAreTolerated() throws {
		var published = RemoteSample.session("a")
		published.phase = "dreaming"
		published.ownerApp = "toaster"
		let status = try status(published)
		#expect(status.phase == .inactive && status.owner?.app == .unknown)
	}

	@Test func disconnectedNodeIsLastKnownAndNotWorkingOrWaiting() throws {
		for phase in [SessionPhase.inFlight, .backgroundWork, .waitingForYou] {
			var published = RemoteSample.session("a", phase: phase)
			published.ownerApp = "terminal"
			published.waitingReason = "permission prompt"
			published.activity = "Thinking…"
			published.subagentCount = 1
			published.model = "opus"
			let status = try status(published, connected: false)
			#expect(status.phase == .inactive && status.owner == nil && status.waitingReason == nil && status.current == nil)
			#expect(status.subagents.isEmpty && status.model == "opus" && status.lastActivityAt == Sample.now)
		}
	}

	@Test func hiddenSessionIgnoresAnUnansweredAskButNotAPrompt() throws {
		var asking = RemoteSample.session("a", phase: .waitingForYou)
		asking.pendingAsk = "Ship?"
		asking.waitingReason = "Ship?"
		#expect(try status(asking, hidden: true).phase == .inactive)
		#expect(try status(asking, hidden: false).phase == .waitingForYou)
		var prompting = RemoteSample.session("b", phase: .waitingForYou)
		prompting.ownerApp = "terminal"
		prompting.waitingReason = "permission prompt"
		#expect(try status(prompting, hidden: true).phase == .waitingForYou)
	}

	@Test func activityLineReadsBack() {
		typealias Activity = SessionProcessStatus.CurrentActivity
		for activity in [Activity.requesting(since: nil), .thinking(since: nil), .writing(since: nil)] {
			#expect(activity.line.flatMap(Activity.init(line:)) == activity)
		}
		#expect(Activity(line: "Read") == .tools([.init(id: "activity", name: "Read")]))
		#expect(Activity(line: "") == nil)
	}
}
