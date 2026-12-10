import SwiftUI
import QuadSessions

/// The phase, since when, and why it waits or what went wrong.
struct PhaseSection: View {
	let status: SessionProcessStatus
	let now: Date

	var body: some View {
		Section {
			Label(status.isCrashed ? "Crashed" : status.phase.displayName, systemImage: status.symbolName)
				.symbolVariant(.fill)
				.font(.headline)
				.foregroundStyle(status.tint)
			if let since = phaseSince {
				LabeledContent("Since") {
					RelativeTimeText(date: since)
				}
			}
			if let explanation = PhaseExplanation.text(for: status, now: now) {
				Text(explanation)
					.foregroundStyle(.secondary)
			}
		}
	}

	/// When the phase began, as far as known: the turn's start while working, else the owner's last status change,
	/// else the last activity.
	private var phaseSince: Date? {
		if status.phase == .inFlight, let start = status.turnStartedAt { return start }
		return status.owner?.statusSince ?? status.lastActivityAt
	}
}

/// What a phase means for the user, where the label alone doesn't say it.
enum PhaseExplanation {
	static func text(for status: SessionProcessStatus, now: Date) -> String? {
		switch status.phase {
		case .stale where status.isCrashed:
			"The process that owned this session ended without cleaning up. Nothing runs it now; resume it to continue."
		case .stale:
			"The process is alive and busy, but nothing was written for \(status.lastActivityAt.map { StatusText.elapsed(now.timeIntervalSince($0)) } ?? "a long time"), no tool runs and it uses almost no CPU."
		case .waitingForYou:
			StatusText.waiting(status)
		case .inactive:
			"No process has this session open."
		default:
			nil
		}
	}
}
