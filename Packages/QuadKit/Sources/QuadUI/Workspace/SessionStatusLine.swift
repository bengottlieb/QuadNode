import SwiftUI
import QuadSessions

/// A stored session row's second line, then its tags: beside it when they fit, else wrapping onto a third line, so a row
/// without tags is always two lines. See `SessionCaptionLine` for the line itself.
struct SessionStatusLine: View {
	let session: SessionSummary
	/// The status shown (`SessionRow` leaves out a done session's stale ask).
	let status: SessionProcessStatus?
	let lane: SessionBoardStatus
	let reason: String?
	let metadata: SessionMetadata
	let details: SessionRowDetails

	var body: some View {
		let tags = metadata.tags.sorted()
		if tags.isEmpty {
			SessionCaptionLine(session: session, status: status, lane: lane, reason: reason, metadata: metadata, details: details)
		} else {
			ViewThatFits(in: .horizontal) {
				HStack {
					SessionCaptionLine(session: session, status: status, lane: lane, reason: reason, metadata: metadata, details: details)
					SessionTagBadges(tags: tags)
				}
				VStack(alignment: .leading) {
					SessionCaptionLine(session: session, status: status, lane: lane, reason: reason, metadata: metadata, details: details)
					SessionTagBadges(tags: tags)
				}
			}
		}
	}
}

/// What a row shows beyond the session itself: the project and branch when no group header names them, the Mac this
/// Mac gave the session up to, and its desktop app profiles.
struct SessionRowDetails {
	var project: ProjectKey? = nil
	var branch: String? = nil
	var movedTo: String? = nil
	var desktopLabels: [String] = []
}

/// One secondary caption line: the provider icon for a non-default (Codex) session, then, while the session needs you
/// or runs, why or what it's doing with the lane timer (`SessionLiveCaption`); otherwise project · branch · relative
/// time (or when its Mac was last seen) · cost, giving way as space runs out (`SessionDetailsCaption`). Rare extras
/// follow (`SessionRowExtras`).
struct SessionCaptionLine: View {
	let session: SessionSummary
	let status: SessionProcessStatus?
	let lane: SessionBoardStatus
	let reason: String?
	let metadata: SessionMetadata
	let details: SessionRowDetails

	var body: some View {
		HStack {
			if session.agent != .claude {
				ProviderIcon(session: session)
			}
			let extrasStatus = session.provider == .codex ? nil : status
			if let status, StatusText.rowCaption(status, lane: lane, reason: reason, now: .now) != nil {
				SessionLiveCaption(status: status, lane: lane, reason: reason)
				SessionRowExtras(session: session, status: extrasStatus, metadata: metadata, details: details)
			} else {
				SessionDetailsCaption(session: session, status: extrasStatus, metadata: metadata, details: details)
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}
}
