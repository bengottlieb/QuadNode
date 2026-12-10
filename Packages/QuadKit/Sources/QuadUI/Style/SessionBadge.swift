import SwiftUI

/// The one capsule: a short label (tag, Mac, desktop app profile, count, "Exited") in `color` on a faint fill of it.
/// Tags use the neutral default, everywhere.
struct SessionBadge: View {
	let title: String
	var color: Color = .secondary
	@ScaledMetric private var inset = 6

	var body: some View {
		Text(title)
			.font(.caption2.weight(.semibold))
			.foregroundStyle(color)
			.padding(.horizontal, inset)
			.background(color.opacity(0.15), in: .capsule)
	}
}
