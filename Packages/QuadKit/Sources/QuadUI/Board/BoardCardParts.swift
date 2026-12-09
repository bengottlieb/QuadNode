import SwiftUI
import QuadModels
import QuadSessions

/// The phase indicator, when `showsActivity` one line on what the session is doing (live while it works), and a usage
/// limit its last turn ended on.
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
		UsageLimitLabel(status: status)
			.font(.caption)
	}
}

/// One line: provider icon, relative modification time, the Waiting/Running timer for the card's `lane` and, if
/// known, the session's cost. The relative time gives way first.
struct BoardCardFooter: View {
	let session: SessionSummary
	let status: SessionProcessStatus
	let lane: SessionBoardStatus

	var body: some View {
		TimelineView(.periodic(from: .now, by: status.phase.isWorking ? 1 : 60)) { context in
			HStack {
				ProviderIcon(session: session)
				RelativeTimeText(date: session.modified, unitsStyle: .abbreviated)
					.layoutPriority(-1)
				Spacer(minLength: 0)
				BoardCardTimer(status: status, lane: lane, now: context.date)
				if let cost = session.costUSD {
					Text(cost, format: .currency(code: "USD"))
						.monospacedDigit()
				}
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}
}

/// The Mac another Mac's session is on and, below it, when it was last seen if it isn't connected.
struct BoardCardNode: View {
	let remote: RemoteSession

	var body: some View {
		VStack(alignment: .leading) {
			NodeBadge(remote: remote)
			NodeLastSeen(remote: remote)
				.font(.caption)
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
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
