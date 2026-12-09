import SwiftUI

#if os(macOS)
	/// "Review with Codex…" in a session row's context menu and the Session menu; hidden without a subject
	/// (`Workspace.codexReviewSubject(for:)`).
	struct ReviewWithCodexButton: View {
		let workspace: Workspace
		let subject: CodexReviewSubject?

		var body: some View {
			if let subject {
				Button("Review with Codex…", systemImage: "text.magnifyingglass") {
					workspace.reviewWithCodex(subject)
				}
				.disabled(workspace.codexReview != nil)
				.help("Have Codex review this session's changes, read-only")
			}
		}
	}
#endif
