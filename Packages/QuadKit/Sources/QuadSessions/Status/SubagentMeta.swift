import Foundation
import QuadModels

/// `<session-id>/subagents/agent-<agentId>.meta.json`, written when a subagent starts (next to its own
/// `agent-<agentId>.jsonl`). Current CLIs add `finished: true` when it ends; older ones never wrote `finished`,
/// so an open launch in the parent transcript decides, and `finished` only rules one out.
public struct SubagentMeta: Sendable, Hashable {
	public let agentId: String
	public var toolUseId: String?
	public var description: String?
	public var agentType: String?
	/// `foreground` or `background` (older CLIs: absent).
	public var requestShape: String?
	public var isFinished: Bool

	public init(agentId: String, toolUseId: String? = nil, description: String? = nil, agentType: String? = nil, requestShape: String? = nil, isFinished: Bool = false) {
		self.agentId = agentId
		self.toolUseId = toolUseId
		self.description = description
		self.agentType = agentType
		self.requestShape = requestShape
		self.isFinished = isFinished
	}

	/// Tolerant: any JSON object decodes; missing fields stay nil.
	public init(agentId: String, json: JSONValue) {
		self.init(agentId: agentId, toolUseId: json["toolUseId"]?.stringValue, description: json["description"]?.stringValue, agentType: json["agentType"]?.stringValue, requestShape: json["requestShape"]?.stringValue, isFinished: json["finished"]?.boolValue == true)
	}

	/// The subagents a transcript shows as running: open `Agent`/`Task` calls (foreground) and background agents
	/// without a completion notification, minus those whose meta says finished. `tails` maps agent id → the fold of
	/// that subagent's own transcript (latest activity and running tools).
	public static func active(in transcript: TranscriptActivity, metas: [SubagentMeta], tails: [String: TranscriptActivity] = [:]) -> [SessionProcessStatus.SubagentActivity] {
		let foreground = transcript.openTools.filter(\.isSubagent).compactMap { call -> SessionProcessStatus.SubagentActivity? in
			let meta = metas.first { $0.toolUseId == call.id }
			guard meta?.isFinished != true else { return nil }
			return SessionProcessStatus.SubagentActivity(id: call.id, agentId: meta?.agentId, description: meta?.description ?? call.summary, agentType: meta?.agentType, startedAt: call.startedAt)
		}
		let background = transcript.backgroundTasks.filter { $0.kind == .agent }.compactMap { task -> SessionProcessStatus.SubagentActivity? in
			let meta = metas.first { $0.agentId == task.id }
			guard meta?.isFinished != true else { return nil }
			return SessionProcessStatus.SubagentActivity(id: task.toolUseId ?? task.id, agentId: task.id, description: meta?.description ?? task.summary, agentType: meta?.agentType, isBackground: true, startedAt: task.startedAt)
		}
		return (foreground + background).map { agent in
			guard let agentId = agent.agentId, let tail = tails[agentId] else { return agent }
			var agent = agent
			agent.lastActivityAt = tail.lastEntryAt
			agent.tools = tail.openTools
			return agent
		}
	}
}
