import Foundation
import QuadSessions

extension ChatModel {
	/// Waiting on the user: a permission request to answer, or a prompt a hook (e.g. the conversation guard) refused.
	public var needsAttention: Bool { !fold.pendingApprovals.isEmpty || fold.blockedPrompt != nil }

	/// This chat's input to the board and smart collections.
	public var activity: SessionActivity { SessionActivity(isBusy: fold.isTurnRunning, needsAttention: needsAttention, phase: phase) }

	/// The chat's phase: waiting for you (approval / refused prompt), in flight (a turn runs), idle, or inactive once
	/// its process has ended.
	public var phase: SessionPhase {
		if !isProcessRunning { return .inactive }
		if needsAttention { return .waitingForYou }
		return fold.isTurnRunning ? .inFlight : .idle
	}

	/// The chat's status in the same shape as sessions owned by other apps (`SessionStatusMonitor`). `monitored` is the
	/// monitor's view of the same session (process tree, subagent files, cost); the chat's own state wins.
	public func processStatus(monitored: SessionProcessStatus? = nil) -> SessionProcessStatus {
		var status = monitored ?? SessionProcessStatus(phase: phase)
		status.phase = phase
		status.waitingReason = fold.attentionReason
		status.owner = isProcessRunning ? ownerInfo(monitored?.owner) : nil
		status.staleOwner = nil
		status.current = phase == .inFlight ? fold.currentActivity : nil
		if let subagents = monitored?.subagents, !subagents.isEmpty {
			status.subagents = subagents
		} else {
			status.subagents = phase == .inFlight ? fold.runningSubagents : []
		}
		status.model = fold.model ?? status.model
		status.canTakeOver = false
		return status
	}

	private func ownerInfo(_ monitored: SessionProcessStatus.Owner?) -> SessionProcessStatus.Owner {
		var owner = monitored ?? SessionProcessStatus.Owner(app: .quadNode, pid: nil)
		owner.app = .quadNode
		return owner
	}
}
