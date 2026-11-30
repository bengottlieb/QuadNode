import Foundation
import QuadSessions

extension ChatModel {
	/// Waiting on the user: a permission request to answer, or a prompt a hook (e.g. the conversation guard) refused.
	public var needsAttention: Bool { !fold.pendingApprovals.isEmpty || fold.blockedPrompt != nil }

	/// This chat's input to the board and smart collections.
	public var activity: SessionActivity { SessionActivity(isBusy: fold.isTurnRunning, needsAttention: needsAttention) }
}
