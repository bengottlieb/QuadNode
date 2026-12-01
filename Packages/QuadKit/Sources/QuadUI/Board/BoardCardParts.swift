import SwiftUI
import QuadSessions

/// The phase indicator and, when `showsActivity`, one line on what the session is doing (live while it works).
struct BoardCardStatus: View {
	let status: SessionProcessStatus
	let showsActivity: Bool

	var body: some View {
		if status.phase != .inactive {
			TimelineView(.periodic(from: .now, by: status.phase.isWorking ? 1 : 60)) { context in
				VStack(alignment: .leading) {
					PhaseLabel(status: status, now: context.date)
						.font(.callout)
					if showsActivity, let activity = StatusText.activity(status, now: context.date) {
						Text(activity)
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(2)
					}
				}
			}
		}
	}
}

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
	let provider: SessionProvider
	let modified: Date
	let cost: Double?

	var body: some View {
		HStack {
			Text(provider.displayName)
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
