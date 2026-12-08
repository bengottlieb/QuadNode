import Foundation
import QuadModels

public extension NodeSession {
	/// The portable part of a listed session and its status; `project` is its `ProjectIdentity.id`.
	init(summary: SessionSummary, status: SessionProcessStatus, project: String) {
		self.init(id: summary.id, rawID: summary.rawID, provider: summary.provider.rawValue, modified: summary.modified, project: project, phase: status.phase.rawValue)
		title = summary.title
		lastPrompt = summary.lastPrompt
		gitBranch = summary.gitBranch
		costUSD = summary.costUSD
		pendingAsk = summary.pendingAsk
		isAutomation = summary.isAutomation
		cwd = summary.cwd
		parentID = summary.parentID
		waitingReason = status.waitingReason
		turnStartedAt = status.turnStartedAt
		lastActivityAt = status.lastActivityAt
		model = status.model
		contextTokens = status.contextTokens
		activity = status.current?.line
		subagentCount = status.subagents.count
		backgroundTaskCount = status.backgroundTasks.count
		ownerApp = status.owner?.app.rawValue
	}
}
