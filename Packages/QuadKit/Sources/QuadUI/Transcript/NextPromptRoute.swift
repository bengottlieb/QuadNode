import SwiftUI

/// Whether a card's answer can go to the session as its next prompt, and how (`WrapUpResponder`: straight to a hosted
/// session, resuming or taking over a stored one here, or the remote composer's route), or why not, in words a disabled
/// button can show. A turn-ending box's choices use only the responder (labels otherwise); a question card shows the reason.
enum NextPromptRoute {
	case available(WrapUpResponder)
	case unavailable(String)

	var responder: WrapUpResponder? {
		if case .available(let responder) = self { responder } else { nil }
	}
}

extension EnvironmentValues {
	/// Set where the newest unanswered AskUserQuestion card (`answerableQuestionID`) can be answered by a prompt: a stored
	/// session here or one on another Mac; given the call's tool_use id. Hosted sessions answer the CLI's request directly
	/// and leave it unset.
	@Entry var questionRoute: (@MainActor (String) -> NextPromptRoute)? = nil
	/// The row id of the newest main-agent AskUserQuestion with no result and no prompt after it
	/// (`QuestionPlacement.answerableID`): the only question card that can still be answered.
	@Entry var answerableQuestionID: String? = nil
}
