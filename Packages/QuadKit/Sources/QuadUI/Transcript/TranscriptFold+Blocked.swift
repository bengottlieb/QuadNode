import Foundation
import QuadModels

/// A prompt a UserPromptSubmit hook refused: it never reached the agent or the transcript.
public struct BlockedPrompt: Sendable, Hashable {
	public let text: String
	public let reason: String
	/// When the hook refused it.
	public var at: Date = .now

	/// Refused by the session guard: another app continued this session since it was loaded.
	public var isContinuedElsewhere: Bool { SessionGuard.isGuardReason(reason) && !isMoved }

	/// Refused because the session is moving or moved to another Mac: reloading doesn't help.
	public var isMoved: Bool { SessionGuard.isMovedReason(reason) }
}

/// `system/informational` with `prompt_submit_outcome.kind == "blocked_by_hook"`, followed by a `result` with `num_turns: 0`.
extension TranscriptFold {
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
		if blocked.isMoved {
			append(.error(reason))
		} else if !blocked.isContinuedElsewhere {
			append(.error("A hook blocked the prompt: \(reason)"))
		}
	}

	/// The blocked prompt's text, once; the hosted session puts it back in the composer.
	public mutating func takeUnsentPrompt() -> String? {
		defer { unsentPrompt = nil }
		return unsentPrompt
	}
}
