import Foundation

/// The CLI's suggested next prompt (`prompt_suggestion`) as the composer offers it: as the placeholder of an empty field
/// while no turn runs, where Tab (or Use Suggestion on iOS) fills it in, ready to send.
enum ComposerSuggestion {
	static func shown(_ suggestion: String?, draft: String, isTurnRunning: Bool) -> String? {
		guard !isTurnRunning, draft.isEmpty, let suggestion, !suggestion.isEmpty else { return nil }
		return suggestion
	}
}
