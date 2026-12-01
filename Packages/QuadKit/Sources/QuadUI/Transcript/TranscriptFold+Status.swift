import Foundation
import QuadSessions

extension TranscriptFold {
	/// Main-agent tool calls without a result in the current turn.
	var openToolCalls: [ToolCall] {
		let turnStart = items.lastIndex { if case .user = $0.kind { true } else { false } } ?? items.startIndex
		return items[turnStart...].compactMap { item in
			guard !item.isSidechain, case .tool(let call) = item.kind, call.result == nil else { return nil }
			return call
		}
	}

	/// What the running turn is doing, from the folded rows (no timestamps: the stream doesn't carry them).
	var currentActivity: SessionProcessStatus.CurrentActivity {
		let tools = openToolCalls.map { SessionProcessStatus.ToolActivity(id: $0.id, name: $0.name, summary: ToolSummary.summary(name: $0.name, input: $0.input)) }
		if !tools.isEmpty { return .tools(tools) }
		switch items.last?.kind {
		case .thinking(_, true): return .thinking(since: nil)
		case .assistant(_, true): return .writing(since: nil)
		default: return .requesting(since: nil)
		}
	}

	/// `Agent`/`Task` calls still running.
	var runningSubagents: [SessionProcessStatus.SubagentActivity] {
		openToolCalls.filter { $0.name == "Agent" || $0.name == "Task" }.map { call in
			SessionProcessStatus.SubagentActivity(id: call.id, description: call.input["description"]?.stringValue, agentType: call.input["subagent_type"]?.stringValue, isBackground: call.input["run_in_background"]?.boolValue == true)
		}
	}
}
