import Foundation

extension SystemNotice {
	/// A `UserPromptSubmit` hook blocked the prompt (`system/informational` with
	/// `prompt_submit_outcome.kind == "blocked_by_hook"`): the hook's reason, else "".
	/// Nil for every other notice. The CLI then sends a `result` with `num_turns: 0`.
	public var promptBlockReason: String? {
		guard subtype == "informational", let outcome = raw["prompt_submit_outcome"], outcome["kind"]?.stringValue == "blocked_by_hook" else { return nil }
		return outcome["reason"]?.stringValue ?? ""
	}
}
