import SwiftUI
import QuadSessions

/// One line: provider icon, then the lane timer ("14m") on Running and Needs You cards, otherwise when it was last
/// active ("4m ago"), and, if known, the session's cost. When the line doesn't fit the cost goes first, then (without a
/// timer) the last-active time.
struct BoardCardFooter: View {
	let session: SessionSummary
	let status: SessionProcessStatus
	let lane: SessionBoardStatus

	var body: some View {
		TimelineView(.periodic(from: .now, by: ticksEverySecond ? 1 : 60)) { context in
			let timer = status.laneTimer(in: lane).map { StatusText.laneTimer($0, now: context.date) }
			let ago = timer == nil ? CompactDuration.ago(session.modified, now: context.date) : nil
			ViewThatFits(in: .horizontal) {
				BoardCardFooterLine(session: session, ago: ago, timer: timer, showsCost: true)
				BoardCardFooterLine(session: session, ago: ago, timer: timer, showsCost: false)
				BoardCardFooterLine(session: session, ago: nil, timer: timer, showsCost: false)
			}
		}
		.font(.caption2)
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}

	/// Seconds show under a minute ("42s"), so tick every second while a timer runs or, without one, the session was
	/// active within the last minute.
	private var ticksEverySecond: Bool {
		status.phase.isWorking || status.laneTimer(in: lane) != nil || Date.now.timeIntervalSince(session.modified) < 60
	}
}

struct BoardCardFooterLine: View {
	let session: SessionSummary
	let ago: String?
	let timer: String?
	let showsCost: Bool

	var body: some View {
		HStack {
			ProviderIcon(session: session)
			if let ago { Text(ago).fixedSize() }
			Spacer(minLength: 0)
			if let timer { Text(timer).monospacedDigit().fixedSize() }
			if showsCost, let cost = session.costUSD {
				Text(cost, format: .currency(code: "USD"))
					.monospacedDigit()
					.fixedSize()
			}
		}
	}
}
