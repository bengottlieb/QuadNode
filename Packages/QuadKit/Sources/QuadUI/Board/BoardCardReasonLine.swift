import SwiftUI
import QuadSessions

/// The card's caption lines, ticking with its timers: the reason line, then the meta line. Seconds show under a minute
/// ("42s"), so they tick every second while the session works, a lane timer runs, or it was active within the last
/// minute; otherwise every minute.
struct BoardCardCaptions: View {
	let session: SessionSummary
	let lane: SessionBoardStatus
	let status: SessionProcessStatus
	let workspace: Workspace

	var body: some View {
		let attention = workspace.attentionReason(for: session)
		let resolution = workspace.resolution(for: session)
		let project = workspace.project(for: session).displayName
		TimelineView(.periodic(from: .now, by: ticksEverySecond ? 1 : 60)) { context in
			let reason = BoardCardReason(lane: lane, status: status, attention: attention, resolution: resolution, now: context.date)
			VStack(alignment: .leading) {
				BoardCardReasonLine(reason: reason, lane: lane, status: status, now: context.date)
				BoardCardMetaLine(session: session, project: project.isEmpty ? nil : project, age: reason.timer == nil ? CompactDuration.ago(session.modified, now: context.date) : nil)
			}
		}
		.font(.caption)
	}

	private var ticksEverySecond: Bool {
		status.phase.isWorking || status.laneTimer(in: lane) != nil || Date.now.timeIntervalSince(session.modified) < 60
	}
}

/// Why the card is in its lane, then the lane timer ("Approve Write · 14m"), in the lane's colour (a stalled or crashed
/// process's own colour instead); the reason truncates, the timer stays whole. A Paused card whose last turn ended on a
/// usage limit shows that (`UsageLimitLabel`) instead. Nothing when there's nothing to say.
struct BoardCardReasonLine: View {
	let reason: BoardCardReason
	let lane: SessionBoardStatus
	let status: SessionProcessStatus
	let now: Date

	var body: some View {
		if lane == .paused, status.usageLimit(now: now) != nil {
			UsageLimitLabel(status: status)
		} else if !reason.isEmpty {
			HStack {
				if let text = reason.text {
					Text(text)
						.lineLimit(1)
						.help(text)
				}
				if reason.text != nil, reason.timer != nil { Text("·") }
				if let timer = reason.timer {
					Text(timer)
						.monospacedDigit()
						.fixedSize()
				}
			}
			.foregroundStyle(status.phase == .stale ? status.tint : lane.tint)
		}
	}
}
