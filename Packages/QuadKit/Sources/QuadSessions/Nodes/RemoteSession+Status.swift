import Foundation
import QuadModels

public extension SessionProcessStatus {
	/// A remote session's status, in the shape the row, board and inspector already show. While it's current
	/// (`RemoteSession.isStatusCurrent`: its node is connected, or was heard from recently): the published phase (an
	/// unknown one is `.inactive`), waiting reason, activity, turn start, owner app (no pid) and subagent and background
	/// task counts (as unnamed entries). Otherwise it may be out of date, so the phase is `.inactive`: nothing counts it as
	/// working or needing you. Usage and last activity are kept either
	/// way; there are never processes, CPU or take-over. Hidden here, a needs-you that comes only from an unanswered ask
	/// doesn't count, as for a local session (`SessionSummary.waitsOnAsk`).
	init(remote: RemoteSession, isHidden: Bool) {
		let published = remote.session
		self.init(phase: .inactive)
		model = published.model
		costUSD = published.costUSD
		contextTokens = published.contextTokens
		turnStartedAt = published.turnStartedAt
		lastActivityAt = published.lastActivityAt ?? published.modified
		guard remote.isStatusCurrent else { return }
		phase = SessionPhase(rawValue: published.phase) ?? .inactive
		owner = published.ownerApp.map { Owner(app: App(rawValue: $0) ?? .unknown, pid: nil) }
		waitingReason = published.waitingReason
		current = published.activity.flatMap(CurrentActivity.init(line:))
		subagents = (0..<max(0, published.subagentCount)).map { SubagentActivity(id: "subagent-\($0)") }
		backgroundTasks = (0..<max(0, published.backgroundTaskCount)).map { BackgroundTask(id: "task-\($0)", kind: .shell, summary: "Background task") }
		if isHidden, phase == .waitingForYou, let ask = published.pendingAsk, published.waitingReason == ask {
			phase = owner == nil ? .inactive : .idle
			waitingReason = nil
		}
	}
}
