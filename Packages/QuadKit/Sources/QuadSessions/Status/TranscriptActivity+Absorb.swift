import Foundation
import QuadModels

extension TranscriptActivity {
	static let syntheticModel = "<synthetic>"

	mutating func absorbAssistant(_ message: TranscriptMessage, at date: Date?) {
		let model = message.message.model
		if model == Self.syntheticModel {
			guard let code = message.error else { return }
			let text = message.message.content.compactMap { if case .text(let text) = $0 { text } else { nil } }.joined()
			let isRateLimit = code.contains("rate_limit")
			let resetsAt = isRateLimit ? UsageLimitReset.date(in: text, after: date ?? .now) : nil
			apiError = SessionProcessStatus.APIErrorState(message: ToolSummary.oneLine(text) ?? code, isRateLimit: isRateLimit, at: date, resetsAt: resetsAt)
			return
		}
		if let model { self.model = model }
		apiError = nil
		if let usage = message.message.usage {
			let tokens = (usage.inputTokens ?? 0) + (usage.cacheReadInputTokens ?? 0) + (usage.cacheCreationInputTokens ?? 0)
			if tokens > 0 { contextTokens = tokens }
		}
		for block in message.message.content {
			switch block {
			case .toolUse(let use):
				openTools.append(.init(id: use.id, name: use.name, summary: ToolSummary.summary(name: use.name, input: use.input), startedAt: date))
				taskList = SessionTaskList.updating(taskList, toolName: use.name, input: use.input)
				note(.toolCall, at: date)
			case .thinking, .redactedThinking: note(.thinking, at: date)
			case .text: note(.writing, at: date)
			default: break
			}
		}
	}

	mutating func absorbUser(_ message: TranscriptMessage, at date: Date?) {
		let results = message.message.content.compactMap { if case .toolResult(let result) = $0 { result } else { nil } }
		if !results.isEmpty {
			for result in results { closeTool(result.toolUseId, output: message.toolUseResult, at: date) }
			note(.requesting, at: date)
		} else if message.typedPrompt != nil || (isSubagent && lastEvent == nil) {
			startTurn(at: date)
		} else if let text = message.message.content.first.flatMap({ if case .text(let text) = $0 { text } else { nil } }), text.hasPrefix("<task-notification>") {
			absorbNotification(text)
			startTurn(at: date)
		}
	}

	/// Removes the call; a result that launched background work (`backgroundTaskId`, `async_launched`) records it.
	mutating func closeTool(_ id: String, output: JSONValue?, at date: Date?) {
		let call = openTools.first { $0.id == id }
		openTools.removeAll { $0.id == id }
		if let taskId = output?["backgroundTaskId"]?.stringValue {
			backgroundTasks.append(.init(id: taskId, kind: .shell, toolUseId: id, summary: call?.summary, startedAt: date))
		} else if output?["status"]?.stringValue == "async_launched", let agentId = output?["agentId"]?.stringValue {
			let summary = output?["description"]?.stringValue.flatMap(ToolSummary.oneLine) ?? call?.summary
			backgroundTasks.append(.init(id: agentId, kind: .agent, toolUseId: id, summary: summary, startedAt: date))
		}
	}

	mutating func absorbSystem(_ system: TranscriptSystemEntry, at date: Date?) {
		guard isSubagent || system.envelope.isSidechain != true else { return }
		switch system.subtype {
		case "stop_hook_summary", "turn_duration":
			openTools.removeAll()
			note(.turnEnded, at: date)
		case "compact_boundary":
			lastCompactionAt = date ?? lastCompactionAt
		case "api_error":
			let error = system.raw["error"]
			let message = error?["formatted"]?.stringValue ?? error?["message"]?.stringValue ?? system.content ?? "API error"
			let isRateLimit = (error?["rateLimits"].map { $0 != .null } ?? false) || message.localizedCaseInsensitiveContains("rate limit")
			apiError = .init(message: ToolSummary.oneLine(message) ?? "API error", isRateLimit: isRateLimit, retryAttempt: system.raw["retryAttempt"]?.intValue, maxRetries: system.raw["maxRetries"]?.intValue, at: date)
		default:
			break
		}
	}

	/// `<task-notification><task-id>…</task-id>…<status>completed</status>…`: the task has stopped (any status but
	/// `running`). Notifications arrive as a queued prompt and then as the user entry that starts the next turn.
	mutating func absorbNotification(_ text: String) {
		guard text.hasPrefix("<task-notification>"), let id = Self.tag("task-id", in: text) else { return }
		if Self.tag("status", in: text) == "running" { return }
		backgroundTasks.removeAll { $0.id == id }
	}

	static func tag(_ name: String, in text: String) -> String? {
		guard let start = text.range(of: "<\(name)>"), let end = text.range(of: "</\(name)>", range: start.upperBound..<text.endIndex) else { return nil }
		return String(text[start.upperBound..<end.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
	}
}
