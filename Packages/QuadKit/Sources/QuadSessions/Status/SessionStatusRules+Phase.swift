import Foundation
import QuadModels

extension SessionStatusRules {
	/// The registry's `status` leads (it is written by the owner itself, within a second in our probes); the transcript
	/// and process tree fill in what it can't say: background work while `idle` (SDK/desktop owners) or while `busy` after
	/// the turn ended (interactive owners count running background agents as busy), a pending ask, a stalled `busy`.
	static func decidePhase(_ status: inout SessionProcessStatus, record: LiveSessionRecord, input: SessionStatusInput) {
		let hasBackgroundWork = !status.backgroundTasks.isEmpty || !status.subagents.isEmpty || !status.runningCommands.isEmpty
		switch record.status {
		case "waiting":
			status.phase = .waitingForYou
			status.waitingReason = record.waitingFor ?? "input needed"
			status.current = input.transcript.current
		case "idle", "shell":
			if input.summary.waitsOnAsk(activity: .idle, now: input.now) {
				status.phase = .waitingForYou
				status.waitingReason = input.summary.pendingAsk
			} else {
				status.phase = hasBackgroundWork || record.status == "shell" ? .backgroundWork : .idle
			}
		default:
			status.current = input.transcript.current
			if status.current == nil, input.transcript.lastEvent == .turnEnded, hasBackgroundWork {
				status.phase = .backgroundWork
			} else {
				status.phase = isStalled(status, input: input) ? .stale : .inFlight
			}
		}
	}

	/// Busy, yet nothing has happened for `stalledAfter`: no transcript write (main or subagent), no tool command, no CPU.
	static func isStalled(_ status: SessionProcessStatus, input: SessionStatusInput) -> Bool {
		guard let last = status.lastActivityAt, input.now.timeIntervalSince(last) > stalledAfter else { return false }
		return status.runningCommands.isEmpty && status.subagents.isEmpty && (input.cpuPercent ?? 0) < stalledCPU
	}

	/// A live owner that isn't QuadNode, idle (not `shell`) for `quietPeriod` with a quiet transcript, and nothing
	/// left running: no tool, subagent, background task, tool command or permission prompt. An unanswered turn-ending
	/// ask (waiting for you while the owner is `idle`) doesn't block: its turn is over, and answering it is a prompt.
	static func canTakeOver(_ status: SessionProcessStatus, now: Date) -> Bool {
		guard let owner = status.owner, owner.app != .quadNode, [.idle, .waitingForYou].contains(status.phase), owner.status == "idle" else { return false }
		guard let since = owner.statusSince, now.timeIntervalSince(since) >= quietPeriod else { return false }
		if let last = status.lastActivityAt, now.timeIntervalSince(last) < quietPeriod { return false }
		return status.subagents.isEmpty && status.backgroundTasks.isEmpty && status.runningCommands.isEmpty
	}
}
