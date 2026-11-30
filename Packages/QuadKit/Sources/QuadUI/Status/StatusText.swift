import Foundation
import QuadSessions

/// One-line texts for a session's status: the compact sidebar label and the tooltip (activity lines are in
/// `StatusText+Activity`). Pure, so the wording is testable.
enum StatusText {
	/// "Working · Bash 0:42", "Working · 2 agents", "Needs you · permission", "Idle", "Background", "Stalled",
	/// "Crashed"; nil for a session nothing runs.
	static func compact(_ status: SessionProcessStatus, now: Date) -> String? {
		switch status.phase {
		case .inactive: nil
		case .idle: "Idle"
		case .backgroundWork: "Background"
		case .stale: status.isCrashed ? "Crashed" : "Stalled"
		case .waitingForYou: joined("Needs you", waitingKind(status))
		case .inFlight: joined("Working", workingDetail(status, now: now))
		}
	}

	/// The compact label's longer form, for a tooltip: phase, owner app and what it's doing.
	static func tooltip(_ status: SessionProcessStatus, now: Date) -> String {
		let owner = (status.owner ?? status.staleOwner).map { " in \($0.app.displayName)" } ?? ""
		let headline = (status.isCrashed ? "Crashed" : status.phase.displayName) + owner
		return [headline, activity(status, now: now)].compactMap { $0 }.joined(separator: " · ")
	}

	/// What a waiting session waits for, in a word or two.
	static func waitingKind(_ status: SessionProcessStatus) -> String? {
		switch status.owner?.waitingFor {
		case "permission prompt": return "permission"
		case "input needed": return "question"
		case "dialog open": return "dialog"
		case .some(let other): return other
		case nil: break
		}
		guard let reason = status.waitingReason else { return nil }
		if status.owner?.app == .quadNode { return reason.hasPrefix("Approve") ? "approval" : "prompt blocked" }
		return "reply"
	}

	/// The first running tool other than a subagent launch with its elapsed time, else the number of subagents.
	static func workingDetail(_ status: SessionProcessStatus, now: Date) -> String? {
		if let tool = status.mainTool {
			return [tool.name, tool.startedAt.map { elapsed(now.timeIntervalSince($0)) }].compactMap { $0 }.joined(separator: " ")
		}
		if !status.subagents.isEmpty { return agents(status.subagents.count) }
		return nil
	}

	static func agents(_ count: Int) -> String {
		count == 1 ? "1 agent" : "\(count) agents"
	}

	/// "0:42", "12:05", "1:02:03".
	static func elapsed(_ interval: TimeInterval) -> String {
		let seconds = max(0, Int(interval))
		let (hours, minutes, rest) = (seconds / 3600, seconds / 60 % 60, seconds % 60)
		let tail = String(format: "%02d", rest)
		return hours > 0 ? "\(hours):\(String(format: "%02d", minutes)):\(tail)" : "\(minutes):\(tail)"
	}

	static func joined(_ parts: String?...) -> String {
		parts.compactMap { $0 }.joined(separator: " · ")
	}
}

extension SessionProcessStatus {
	/// The owning process is gone (a leftover registry record), as opposed to a live process that looks stuck.
	var isCrashed: Bool { phase == .stale && owner == nil }

	/// The oldest running main-thread tool that isn't a subagent launch.
	var mainTool: ToolActivity? {
		guard case .tools(let tools) = current else { return nil }
		return tools.first { !$0.isSubagent }
	}
}
