import SwiftUI
import QuadSessions

/// Provider icon, the phase icon (text in its tooltip), a usage limit the last turn ended on, relative time (for another Mac's that isn't connected, when it was last
/// seen instead) and cost.
struct SessionStatusLine: View {
	let session: SessionSummary
	let status: SessionProcessStatus?

	var body: some View {
		HStack {
			ProviderIcon(session: session)
			if session.provider != .codex, let status {
				PhaseBadge(status: status)
				UsageLimitLabel(status: status, isCompact: true)
				OpenAppsBadge(apps: status.openApps)
			}
			if let remote = session.remote, !remote.isConnected {
				NodeLastSeen(remote: remote)
			} else {
				RelativeTimeText(date: session.modified)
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
