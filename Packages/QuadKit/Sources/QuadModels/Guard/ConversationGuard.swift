import Foundation

/// The conversation guard: CLI hooks (`quadnode-guard`) that stop a prompt when another process has
/// added turns to the session since this process loaded it, so the transcript doesn't silently fork.
/// See docs/protocol.md, "Conversation guard".
public enum ConversationGuard {
	/// The reason the `UserPromptSubmit` hook gives when it blocks a prompt. Shown by every client;
	/// QuadNode recognizes it in `system/informational` → `prompt_submit_outcome.reason`.
	public static let blockReason = "This conversation was continued in another app since this window loaded it. Reopen or reload it to pick up those turns, or send the same message again to continue anyway."

	/// The reason when this process resumed the stale branch a refused prompt left behind: the CLI loads
	/// that dead end (newest row and checkpoint) until the process that has the newer turns writes again.
	public static let staleBranchReason = "This window loaded the conversation without another app's latest turns: a refused prompt left them on a separate branch. Continue in the app that has them, or send the same message again to continue from here anyway."

	/// Whether a hook's block reason is one of the guard's.
	public static func isGuardReason(_ reason: String) -> Bool {
		reason == blockReason || reason == staleBranchReason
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
