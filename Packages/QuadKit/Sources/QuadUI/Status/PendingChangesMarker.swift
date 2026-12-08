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

extension PendingChanges {
	/// "Uncommitted changes", "3 unpushed commits", or both; nil when nothing is pending.
	var summary: String? {
		let unpushed = unpushedCount == 1 ? "1 unpushed commit" : "\(unpushedCount) unpushed commits"
		switch (hasUncommitted, unpushedCount > 0) {
		case (true, true): return "Uncommitted changes and \(unpushed)"
		case (true, false): return "Uncommitted changes"
		case (false, true): return unpushed.prefix(1).uppercased() + unpushed.dropFirst()
		case (false, false): return nil
		}
	}
}
