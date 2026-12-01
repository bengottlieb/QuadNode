import SwiftUI
import QuadSessions

/// The compact status label of sidebar rows and board cards ("Working · Bash 0:42", "Needs you · permission", …),
/// with the longer form as its tooltip. Ticks every second while the session works; nothing for an inactive session.
struct PhaseIndicator: View {
	let status: SessionProcessStatus

	var body: some View {
		if status.phase.isWorking {
			TimelineView(.periodic(from: .now, by: 1)) { context in
				PhaseLabel(status: status, now: context.date)
			}
			.layoutPriority(1)
		} else {
			PhaseLabel(status: status, now: .now)
		}
	}
}

struct PhaseLabel: View {
	let status: SessionProcessStatus
	let now: Date

	var body: some View {
		if let text = StatusText.compact(status, now: now) {
			Label {
				Text(text)
					.monospacedDigit()
			} icon: {
				PhaseIcon(status: status)
			}
			.foregroundStyle(status.tint)
			.lineLimit(1)
			.layoutPriority(1)
			.help(StatusText.tooltip(status, now: now))
		}
	}
}

/// Working phases get a native spinner (AppKit animates it without touching the SwiftUI graph); a repeating SwiftUI
/// or symbol animation re-lays out the whole window every frame (measured ~24% CPU with one working session).
struct PhaseIcon: View {
	let status: SessionProcessStatus

	var body: some View {
		if status.phase.isWorking {
			ProgressView()
				.controlSize(.small)
				.tint(status.tint)
		} else {
			Image(systemName: status.symbolName)
				.foregroundStyle(status.tint)
		}
	}
}

extension SessionProcessStatus {
	var symbolName: String {
		switch phase {
		case .inactive: "circle"
		case .idle: "pause.circle.fill"
		case .inFlight: "bolt.circle.fill"
		case .backgroundWork: "gearshape.2.fill"
		case .waitingForYou: "exclamationmark.bubble.fill"
		case .stale: isCrashed ? "xmark.octagon.fill" : "exclamationmark.triangle.fill"
		}
	}

	var tint: Color {
		switch phase {
		case .inactive: .secondary
		case .idle: .green
		case .inFlight: .blue
		case .backgroundWork: .teal
		case .waitingForYou: .orange
		case .stale: isCrashed ? .red : .yellow
		}
	}
}
