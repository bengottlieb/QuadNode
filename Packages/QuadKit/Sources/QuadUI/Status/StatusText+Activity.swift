import Foundation
import QuadSessions

extension StatusText {
	/// One line on what the session is doing (the board card's activity line); nil when there's nothing to add.
	static func activity(_ status: SessionProcessStatus, now: Date) -> String? {
		switch status.phase {
		case .inactive: return nil
		case .idle: return status.owner?.isRemoteControlled == true ? "Remote Control linked" : nil
		case .inFlight: return working(status)
		case .backgroundWork: return background(status)
		case .waitingForYou: return waiting(status)
		case .stale: return stale(status, now: now)
		}
	}

	static func working(_ status: SessionProcessStatus) -> String? {
		if let error = status.apiError { return apiError(error) }
		if let tool = status.mainTool { return toolLine(tool) }
		switch status.current {
		case .thinking: return "Thinking…"
		case .writing: return "Writing…"
		case .requesting: return status.subagents.isEmpty ? "Waiting for the model…" : "\(agents(status.subagents.count)) running"
		case .tools: return status.subagents.isEmpty ? nil : "\(agents(status.subagents.count)) running"
		case nil: return nil
		}
	}

	static func background(_ status: SessionProcessStatus) -> String? {
		if let task = status.backgroundTasks.first { return task.summary ?? "Background \(task.kind.rawValue)" }
		if let command = status.runningCommands.first { return "Running \(command.displayName)" }
		return status.subagents.isEmpty ? nil : "\(agents(status.subagents.count)) running"
	}

	static func waiting(_ status: SessionProcessStatus) -> String? {
		let app = status.owner?.app
		if let waitingFor = status.owner?.waitingFor, let app {
			let tool = status.mainTool.map { " for \(toolLine($0))" } ?? ""
			return "\(waitingFor.capitalizedFirst)\(tool) in \(app.displayName)"
		}
		return status.waitingReason.map { $0.split(whereSeparator: \.isNewline).joined(separator: " ") }
	}

	static func stale(_ status: SessionProcessStatus, now: Date) -> String? {
		if status.isCrashed {
			let pid = status.staleOwner?.pid.map { " (pid \($0))" } ?? ""
			return "The \(status.staleOwner?.app.displayName ?? "owning") process\(pid) is gone"
		}
		if let error = status.apiError { return apiError(error) }
		guard let last = status.lastActivityAt else { return "No sign of activity" }
		return "No activity for \(elapsed(now.timeIntervalSince(last)))"
	}

	static func toolLine(_ tool: SessionProcessStatus.ToolActivity) -> String {
		tool.summary.map { "\(tool.name): \($0)" } ?? tool.name
	}

	static func apiError(_ error: SessionProcessStatus.APIErrorState) -> String {
		let retry = error.retryAttempt.map { attempt in " — retry \(attempt)\(error.maxRetries.map { " of \($0)" } ?? "")" } ?? ""
		return (error.isRateLimit ? "Rate limited" : error.message) + retry
	}
}

extension String {
	/// The string with its first character uppercased ("permission prompt" → "Permission prompt").
	var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
