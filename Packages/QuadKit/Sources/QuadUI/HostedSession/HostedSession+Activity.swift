import Foundation
import QuadSessions

extension HostedSession {
	/// Waiting on the user: a permission request to answer, or a prompt a hook (e.g. the session guard) refused.
	public var needsAttention: Bool { !fold.pendingApprovals.isEmpty || fold.blockedPrompt != nil }

	/// This hosted session's input to the board and smart collections.
	public var activity: SessionActivity { SessionActivity(isBusy: fold.isTurnRunning, needsAttention: needsAttention, phase: phase) }

	/// The hosted session's phase: waiting for you (approval / refused prompt), in flight (a turn runs), idle, or inactive once
	/// its process has ended.
	public var phase: SessionPhase {
		if !isProcessRunning { return .inactive }
		if needsAttention { return .waitingForYou }
		return fold.isTurnRunning ? .inFlight : .idle
	}

	/// The hosted session's status in the same shape as sessions owned by other apps (`SessionStatusMonitor`). `monitored` is the
	/// monitor's view of the same session (process tree, subagent files, cost); the hosted session's own state wins.
	public func processStatus(monitored: SessionProcessStatus? = nil) -> SessionProcessStatus {
		var status = monitored ?? SessionProcessStatus(phase: phase)
		status.phase = phase
		status.waitingReason = fold.attentionReason
		status.waitingStartedAt = phase == .waitingForYou ? fold.waitingSince : nil
		// The monitor may have picked another app's process as the session's owner; then that app is open alongside.
		if let other = monitored?.owner, other.app != .quadNode {
			status.otherOwners = [other] + status.otherOwners.filter { $0.app != .quadNode }
		} else {
			status.otherOwners = status.otherOwners.filter { $0.app != .quadNode }
		}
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
		if let monitored, monitored.app == .quadNode { return monitored }
		return SessionProcessStatus.Owner(app: .quadNode, pid: nil)
	}
}
