import SwiftUI
import QuadSessions

/// A dashed circle on an unresolved session (running, or carrying its working copy's pending changes); nothing when
/// it's resolved. In the title line of sidebar rows and board cards.
struct UnresolvedMark: View {
	let resolution: SessionResolution

	var body: some View {
		if let summary = resolution.summary {
			Image(systemName: SessionStateStyle.unresolved.symbolName)
				.foregroundStyle(SessionStateStyle.unresolved.color)
				.help(resolution.explanation ?? summary)
				.accessibilityLabel(summary)
				.accessibilityIdentifier("unresolvedMark")
		}
	}
}
