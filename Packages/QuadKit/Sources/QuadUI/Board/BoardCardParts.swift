import SwiftUI

/// Project (or folder) name and branch.
struct BoardCardLocation: View {
	let project: String
	let branch: String?

	var body: some View {
		HStack {
			Label(project, systemImage: "folder")
			if let branch {
				Label(branch, systemImage: "arrow.triangle.branch")
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}
}

/// Relative modification time and, if known, the session's cost.
struct BoardCardFooter: View {
	let modified: Date
	let cost: Double?

	var body: some View {
		HStack {
			Text(modified, format: .relative(presentation: .named))
			Spacer()
			if let cost {
				Text(cost, format: .currency(code: "USD"))
					.monospacedDigit()
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
	}
}

/// The session's tags as capsules (nothing when it has none).
struct BoardCardTags: View {
	let tags: [String]
	@ScaledMetric private var inset = 6

	var body: some View {
		if !tags.isEmpty {
			HStack {
				ForEach(tags, id: \.self) { tag in
					Text(tag)
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.tint)
						.lineLimit(1)
						.padding(.horizontal, inset)
						.background(Color.accentColor.opacity(0.15), in: .capsule)
				}
			}
		}
	}
}
