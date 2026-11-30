import Foundation
import QuadModels

/// A prompt a UserPromptSubmit hook refused: it never reached the conversation or the transcript.
public struct BlockedPrompt: Sendable, Hashable {
	public let text: String
	public let reason: String

	/// Refused by the conversation guard: another app continued this session since it was loaded.
	public var isContinuedElsewhere: Bool { ConversationGuard.isGuardReason(reason) }
}

/// `system/informational` with `prompt_submit_outcome.kind == "blocked_by_hook"`, followed by a `result` with `num_turns: 0`.
extension ChatFold {
	/// Takes back the prompt's bubble (if it's still the last row) so its text can return to the composer.
	mutating func applyPromptBlocked(reason: String) {
		var text = ""
		if case .user(let sent) = items.last?.kind {
			text = sent
			items.removeLast()
		}
		let blocked = BlockedPrompt(text: text, reason: reason)
		blockedPrompt = blocked
		unsentPrompt = text.isEmpty ? nil : text
		isTurnRunning = false
		skipNextTurnFooter = true
		if !blocked.isContinuedElsewhere { append(.error("A hook blocked the prompt: \(reason)")) }
	}

	/// The blocked prompt's text, once; the chat puts it back in the composer.
	public mutating func takeUnsentPrompt() -> String? {
		defer { unsentPrompt = nil }
		return unsentPrompt
	}
}
