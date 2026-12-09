import SwiftUI
import QuadModels

/// A compact marker for uncommitted changes (a pencil) and unpushed commits (an up arrow with their count); nothing when
/// nothing is pending or the state is unknown. On sidebar branch rows, project headers and board cards.
struct PendingChangesMarker: View {
	let changes: PendingChanges?

	var body: some View {
		if let changes, let summary = changes.summary {
			HStack {
				if changes.hasUncommitted {
					Image(systemName: "pencil")
				}
				if changes.unpushedCount > 0 {
					Label {
						Text(changes.unpushedCount, format: .number)
							.monospacedDigit()
					} icon: {
						Image(systemName: "arrow.up")
					}
					.labelStyle(.titleAndIcon)
				}
			}
			.font(.caption.weight(.semibold))
			.imageScale(.small)
			.foregroundStyle(.tint)
			.fixedSize()
			.help(summary)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(summary)
		}
	}
}
