import SwiftUI

/// Where the newest unanswered turn-ending box's choices go: clicking one sends its label as the session's next prompt,
/// as the desktop app does. Built for a session on another Mac (`init(nodeLink:remote:)`), a hosted session
/// (`HostedSession.wrapUpResponder`) or a stored session here (`Workspace.wrapUpResponder(for:)`); without one a box's
/// choices are labels. Review with Codex's Send to Session takes the same route (`Workspace.nextPromptSender(for:)`).
struct WrapUpResponder {
	/// False while the session can't take the label now (a turn runs, a send is in flight, approvals wait, it's opening).
	var isEnabled: Bool
	/// The line under the choices saying where a choice goes, when that isn't simply the session's next prompt here.
	var caption: String? = nil
	/// Sends the label; returns an id `status` reports on, or nil when there's nothing to track here.
	let send: @MainActor (String) -> UUID?
	var status: @MainActor (UUID) -> Progress? = { _ in nil }

	/// Where a sent choice stands.
	enum Progress: Equatable {
		case sending
		case sent
		/// Why it didn't go through.
		case problem(String)
	}
}

extension EnvironmentValues {
	/// Set where a box's choices can answer it; without it a box's choices are labels.
	@Entry var wrapUpResponder: WrapUpResponder? = nil
	/// The row id of the newest box with a question and no prompt after it (`WrapUpPlacement.answerableID`): the
	/// only one whose choices can still answer it.
	@Entry var answerableWrapUpID: String? = nil
}
