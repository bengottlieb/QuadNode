import SwiftUI
import QuadSessions

/// A board card's "Waiting 14 min" / "Running 6 min" timer, for the card's lane; nothing when the start isn't known.
struct BoardCardTimer: View {
	let status: SessionProcessStatus
	let lane: SessionBoardStatus
	let now: Date

	var body: some View {
		if let timer = status.laneTimer(in: lane) {
			Text(StatusText.laneTimer(timer, now: now))
				.font(.caption)
				.foregroundStyle(.secondary)
				.monospacedDigit()
				.lineLimit(1)
		}
	}
}
