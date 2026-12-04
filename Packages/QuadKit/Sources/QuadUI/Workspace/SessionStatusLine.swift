import SwiftUI
import QuadSessions

/// Provider, the phase icon (text in its tooltip), relative time (for another Mac's that isn't connected, when it was last
/// seen instead) and cost.
struct SessionStatusLine: View {
	let session: SessionSummary
	let status: SessionProcessStatus?

	var body: some View {
		HStack {
			Text(session.agentName)
			if session.provider != .codex, let status {
				PhaseBadge(status: status)
				OpenAppsBadge(apps: status.openApps)
			}
			if let remote = session.remote, !remote.isConnected {
				NodeLastSeen(remote: remote)
			} else {
				Text(session.modified, format: .relative(presentation: .named))
			}
			if let cost = session.costUSD {
				Text(cost, format: .currency(code: "USD"))
					.monospacedDigit()
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}
}
