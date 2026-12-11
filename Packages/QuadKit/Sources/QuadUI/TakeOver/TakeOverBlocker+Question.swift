import Foundation
import QuadSessions

/// The one exception to `check`'s rules, for answering a question by taking the session over (the question card's
/// "Have QuadNode take over the session", here or from another Mac): an owner waiting on that very question may be taken
/// over. The owner then still shows the question, and answering it there afterwards would split the session, so the card
/// warns (`questionWarning(app:)`). Every other takeover, and every other kind of waiting, goes by `check` alone.
extension TakeOverBlocker {
	/// The line under the button while the owner still waits on the question; `app` is its display name.
	static func questionWarning(app: String?) -> String {
		"Don’t answer it in \(app ?? "the other app") afterwards: that would split the session."
	}

	/// `check`, except that with `answering` (an AskUserQuestion call's tool_use id) a `.waiting` blocker is lifted when
	/// the owner (the only one) waits for input (`waiting`, `input needed`) with nothing else running, and that call is the
	/// session's pending question (`SessionSummary.pendingQuestionID`).
	public static func check(session: SessionSummary, status: SessionProcessStatus, isGuardInstalled: Bool, hasHostedSession: Bool, answering toolUseID: String?) -> TakeOverBlocker? {
		let blocker = check(session: session, status: status, isGuardInstalled: isGuardInstalled, hasHostedSession: hasHostedSession)
		guard let toolUseID, case .waiting? = blocker, isWaitingOnQuestion(toolUseID, session: session, status: status) else { return blocker }
		return nil
	}

	static func isWaitingOnQuestion(_ toolUseID: String, session: SessionSummary, status: SessionProcessStatus) -> Bool {
		guard let owner = status.owner, owner.status == "waiting", owner.waitingFor == "input needed", status.otherOwners.isEmpty else { return false }
		guard session.pendingQuestionID == toolUseID else { return false }
		return status.subagents.isEmpty && status.backgroundTasks.isEmpty && status.runningCommands.isEmpty
	}
}
