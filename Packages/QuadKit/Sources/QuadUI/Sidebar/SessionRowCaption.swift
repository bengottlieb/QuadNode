import SwiftUI
import QuadSessions

/// Why the session needs you (in `.needsYou`) or what it's doing (in the Running tint), then the lane timer ("14m"), as a
/// board card times it. Ticks every second while it works or a timer runs, else every minute.
struct SessionLiveCaption: View {
	let status: SessionProcessStatus
	let lane: SessionBoardStatus
	let reason: String?

	var body: some View {
		let ticksEverySecond = status.phase.isWorking || status.laneTimer(in: lane) != nil
		TimelineView(.periodic(from: .now, by: ticksEverySecond ? 1 : 60)) { context in
			HStack {
				if let caption = StatusText.rowCaption(status, lane: lane, reason: reason, now: context.date) {
					Text(caption)
						.foregroundStyle(lane.tint)
						.help(caption)
				}
				if let timer = status.laneTimer(in: lane) {
					Text(StatusText.laneTimer(timer, now: context.date))
						.monospacedDigit()
						.fixedSize()
				}
			}
		}
	}
}

/// "project · branch · 5 minutes ago · $1.20": the project and branch when given (they truncate first), then the
/// relative time, or for another Mac's session that isn't connected when it was last seen, then the cost if known.
struct SessionDetailsText: View {
	let session: SessionSummary
	let project: String?
	let branch: String?

	init(session: SessionSummary, project: ProjectKey?, branch: String?) {
		self.session = session
		self.project = project?.displayName
		self.branch = branch
	}

	var body: some View {
		let location = [project, branch].compactMap { $0 }.joined(separator: " · ")
		HStack(spacing: 0) {
			if !location.isEmpty {
				Text("\(location) · ")
					.truncationMode(.middle)
			}
			Group {
				if let remote = session.remote, !remote.isConnected {
					NodeLastSeen(remote: remote)
				} else {
					RelativeTimeText(date: session.modified)
				}
				if let cost = session.costUSD {
					Text(" · \(cost.formatted(.currency(code: "USD")))")
						.monospacedDigit()
				}
			}
			.fixedSize()
			.layoutPriority(1)
		}
	}
}

/// The row's rare extras, as plain words and small items: Hidden, Archived, "Moved to ‹Mac›", desktop app profiles, a
/// usage limit the last turn ended on (compact) and "open in N apps".
struct SessionRowExtras: View {
	let session: SessionSummary
	let status: SessionProcessStatus?
	let metadata: SessionMetadata
	let details: SessionRowDetails

	var body: some View {
		if metadata.isHidden {
			Text("Hidden")
				.help("Hidden in QuadNode")
		}
		if session.isArchived {
			Text("Archived")
				.help("Archived in the desktop app")
		}
		if let movedTo = details.movedTo {
			MovedAwayBadge(nodeName: movedTo)
		}
		DesktopAppBadges(labels: details.desktopLabels)
		if let status {
			UsageLimitLabel(status: status, isCompact: true)
			OpenAppsBadge(apps: status.openApps)
		}
	}
}

/// The session's tags as neutral capsules.
struct SessionTagBadges: View {
	let tags: [String]

	var body: some View {
		HStack {
			ForEach(tags, id: \.self) { tag in
				SessionBadge(title: tag)
					.lineLimit(1)
			}
		}
	}
}
