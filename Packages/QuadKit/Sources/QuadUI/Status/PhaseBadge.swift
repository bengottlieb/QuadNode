import SwiftUI
import QuadSessions

/// The sidebar row's status: just the phase icon (spinner while working), with the compact label and the longer
/// form as its tooltip and accessibility label. Nothing for an idle or inactive session.
struct PhaseBadge: View {
	let status: SessionProcessStatus

	var body: some View {
		if status.phase != .idle && status.phase != .inactive {
			if status.phase.isWorking {
				TimelineView(.periodic(from: .now, by: 1)) { context in
					PhaseBadgeIcon(status: status, now: context.date)
				}
			} else {
				PhaseBadgeIcon(status: status, now: .now)
			}
		}
	}
}

struct PhaseBadgeIcon: View {
	let status: SessionProcessStatus
	let now: Date

	var body: some View {
		let text = StatusText.compact(status, now: now) ?? status.phase.displayName
		PhaseIcon(status: status)
			.help([text, StatusText.tooltip(status, now: now)].joined(separator: "\n"))
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(text)
	}
}
