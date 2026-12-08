import Foundation

/// The session guard: CLI hooks (`quadnode-guard`) that stop a prompt when another process has
/// added turns to the session since this process loaded it, so the transcript doesn't silently fork.
/// See docs/protocol.md, "Session guard".
public enum SessionGuard {
	/// The reason the `UserPromptSubmit` hook gives when it blocks a prompt. Shown by every client;
	/// QuadNode recognizes it in `system/informational` → `prompt_submit_outcome.reason`.
	public static let blockReason = "This session was continued in another app since this window loaded it. Reopen or reload it to pick up those turns, or send the same message again to continue anyway."

	/// The reason when this process resumed the stale branch a refused prompt left behind: the CLI loads
	/// that dead end (newest row and checkpoint) until the process that has the newer turns writes again.
	public static let staleBranchReason = "This window loaded the session without another app's latest turns: a refused prompt left them on a separate branch. Continue in the app that has them, or send the same message again to continue from here anyway."

	/// The reason when the session was moved to another Mac (`<guard dir>/moved/<sessionId>.json`): every prompt here is
	/// refused, with no send-again escape, until it's reclaimed.
	public static func movedReason(to nodeName: String) -> String {
		let name = nodeName.trimmingCharacters(in: .whitespacesAndNewlines)
		return movedReasonPrefix + "\(name.isEmpty ? "another Mac" : name). Continue it there, or reclaim it in QuadNode on this Mac."
	}

	/// What every `movedReason(to:)` starts with.
	static let movedReasonPrefix = "This session was moved to "

	/// Whether a hook's block reason is a moved session's (`movedReason(to:)`).
	public static func isMovedReason(_ reason: String) -> Bool {
		reason.hasPrefix(movedReasonPrefix)
	}

	/// The reasons helpers installed before the rename to "session guard" give; a helper is only replaced
	/// when the guard is reinstalled from Settings, so these are still recognized.
	static let legacyReasons: Set<String> = [
		"This conversation was continued in another app since this window loaded it. Reopen or reload it to pick up those turns, or send the same message again to continue anyway.",
		"This window loaded the conversation without another app's latest turns: a refused prompt left them on a separate branch. Continue in the app that has them, or send the same message again to continue from here anyway.",
	]

	/// Whether a hook's block reason is one of the guard's (current or legacy wording, or a moved session's).
	public static func isGuardReason(_ reason: String) -> Bool {
		reason == blockReason || reason == staleBranchReason || reason.hasPrefix(movedReasonPrefix) || legacyReasons.contains(reason)
	}

	/// The helper's executable name (in the app bundle's `Contents/Helpers` and the installed copy).
	public static let helperName = "quadnode-guard"

	/// The helper's subcommands, one per hook event.
	public enum Event: String, Sendable, CaseIterable {
		case sessionStart = "session-start"
		case stop
		case prompt
		/// The process is exiting, after it wrote its last rows (repairs a dead end it left behind).
		case sessionEnd = "session-end"

		/// The settings.json hook event this subcommand is registered under.
		public var hookEventName: String {
			switch self {
			case .sessionStart: "SessionStart"
			case .stop: "Stop"
			case .prompt: "UserPromptSubmit"
			case .sessionEnd: "SessionEnd"
			}
		}
	}
}
