import Foundation
import QuadModels

extension ToolCall {
	/// The agent's multiple-choice questions, when this is an `AskUserQuestion` call: shown as a question card, not a tool.
	var askUserQuestion: AskUserQuestion? { AskUserQuestion(toolName: name, input: input) }
}

extension PermissionRequest {
	/// The questions of a `can_use_tool` request for `AskUserQuestion`: answered on a question card, not allowed as is.
	var askUserQuestion: AskUserQuestion? { AskUserQuestion(toolName: toolName, input: input) }
}
