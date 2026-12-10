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

/// The row's rare extras, as plain words and small items: Hidden, Archived, "Moved to ‹Mac›", desktop app profiles, a
/// usage limit the last turn ended on (compact) and "open in N apps". Without `showsWords` it leaves out the words
/// (`words`), which the row's tooltip lists.
struct SessionRowExtras: View {
	let session: SessionSummary
	let status: SessionProcessStatus?
	let metadata: SessionMetadata
	let details: SessionRowDetails
	var showsWords = true

	/// The extras shown as words: Hidden, Archived, "Moved to ‹Mac›".
	static func words(session: SessionSummary, metadata: SessionMetadata, details: SessionRowDetails) -> [String] {
		var words: [String] = []
		if metadata.isHidden { words.append("Hidden") }
		if session.isArchived { words.append("Archived") }
		if let movedTo = details.movedTo { words.append(MoveSessionText.movedTo(movedTo)) }
		return words
	}

	var body: some View {
		if showsWords && metadata.isHidden {
			Text("Hidden")
				.help("Hidden in QuadNode")
		}
		if showsWords && session.isArchived {
			Text("Archived")
				.help("Archived in the desktop app")
		}
		if showsWords, let movedTo = details.movedTo {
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
