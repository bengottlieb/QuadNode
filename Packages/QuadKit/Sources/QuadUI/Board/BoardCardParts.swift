import SwiftUI
import SharedSettings
import QuadSessions

/// The card's first line beside its symbol: the title (dimmed for a Mac not connected now), the unresolved mark where the
/// lane doesn't already say it, and the pin.
struct BoardCardTitle: View {
	let session: SessionSummary
	let lane: SessionBoardStatus
	let workspace: Workspace
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		HStack(alignment: .firstTextBaseline) {
			Text(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
				.lineLimit(2)
				.foregroundStyle(session.remote?.isConnected == false ? .secondary : .primary)
			Spacer(minLength: 0)
			if lane.showsUnresolvedMark {
				UnresolvedMark(resolution: workspace.resolution(for: session))
					.font(.caption)
			}
			if workspace.metadata.metadata(for: session.id).isPinned {
				Image(systemName: "pin.fill")
					.font(.caption)
					.foregroundStyle(.secondary)
					.help("Pinned")
			}
		}
		.font(.headline)
	}
}

/// The card's leading symbol, alone in its column: the sidebar rows' rule (`SessionStateStyle(row:status:)`: the lane's,
/// or stalled / crashed for a stale process unless it's done), or the native spinner over its space while the session
/// works (AppKit animates it without re-laying out the window, see `PhaseIcon`); the symbol keeps the title's baseline.
struct BoardCardSymbol: View {
	let lane: SessionBoardStatus
	let status: SessionProcessStatus

	var body: some View {
		let style = SessionStateStyle(row: lane, status: status)
		Group {
			if status.phase.isWorking {
				StateSymbol(style: style)
					.hidden()
					.overlay {
						ProgressView()
							.controlSize(.small)
							.tint(status.tint)
					}
			} else {
				StateSymbol(style: style)
			}
		}
		.font(.headline)
		.help(StatusText.rowSymbolHelp(status, lane: lane, now: .now))
	}
}

/// The card's last line, when there's something for it: the Mac another Mac's session is on (and when it was last
/// seen, if it isn't connected), then the session's tags as neutral capsules.
struct BoardCardPlace: View {
	let remote: RemoteSession?
	let tags: [String]

	var body: some View {
		if remote != nil || !tags.isEmpty {
			HStack {
				if let remote {
					NodeBadge(remote: remote)
					NodeLastSeen(remote: remote)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				ForEach(tags, id: \.self) { tag in
					SessionBadge(title: tag)
						.lineLimit(1)
				}
			}
		}
	}
}
