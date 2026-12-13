import SwiftUI

/// "Always Allow ▾": the CLI's suggestions as menu items in plain words (e.g. "Always allow “git push *”
/// in this project (just you)"). Choosing one allows this request and applies the rule.
struct AlwaysAllowControl: View {
	let suggestions: [PermissionSuggestion]
	let choose: (PermissionSuggestion) -> Void

	var body: some View {
		if !suggestions.isEmpty {
			Menu("Always Allow") {
				ForEach(suggestions) { suggestion in
					Button(suggestion.plainTitle) { choose(suggestion) }
				}
			}
			.fixedSize()
			.help("Allow this and add a rule so it’s allowed from now on.")
		}
	}
}
