import SwiftUI
import SharedSettings
import QuadSessions

/// A stored session, two lines (three when its tags don't fit beside line 2):
/// - leading, aligned with the title's first line, the state symbol of the board lane it's in (`PhaseBadge`), so the
///   sidebar and the board agree; a spinner while it works, the stalled / crashed symbol for such a process;
/// - line 1: the title (one line, truncated; secondary when done or its Mac isn't connected), then, for another Mac's
///   session, that Mac's capsule, and a small pin when pinned;
/// - line 2: `SessionStatusLine`: why it needs you or what it's doing with the lane timer, else project · branch ·
///   time · cost, then rare extras and the tags.
/// The full title, then why it's unresolved when it is, is the row's tooltip.
struct SessionRow: View {
	let session: SessionSummary
	let metadata: SessionMetadata
	let status: SessionProcessStatus
	/// The board lane it's in (`Workspace.sidebarLane(for:)`).
	let lane: SessionBoardStatus
	/// Why it needs you (`Workspace.attentionReason(for:)`).
	var reason: String? = nil
	/// The project (when no project header encloses the row) and branch (when no branch group does), the Mac it was
	/// given up to and its desktop app profiles (empty unless there's more than one profile).
	var details = SessionRowDetails()
	/// The workspace whose sidebar filter the Mac capsule toggles; nil: the capsule is a plain label.
	var nodeFilter: Workspace? = nil
	/// Its explanation is the row's tooltip.
	var resolution: SessionResolution = .resolved
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		let shown = shownStatus
		HStack(alignment: .firstTextBaseline) {
			PhaseBadge(style: SessionStateStyle(row: lane, status: shown), status: shown, lane: lane)
			VStack(alignment: .leading) {
				SessionTitleLine(session: session, metadata: metadata, nodeFilter: nodeFilter)
				SessionStatusLine(session: session, status: shown, lane: lane, reason: reason, metadata: metadata, details: details)
			}
		}
		.help(tooltip)
	}

	/// The full shown title, then the extras' words (which a narrow caption leaves out), then a blank line and why it's
	/// unresolved, when it is.
	private var tooltip: String {
		var text = session.displayTitle.sessionTitle(hidingTags: hidesTitleTags)
		let words = SessionRowExtras.words(session: session, metadata: metadata, details: details)
		if !words.isEmpty { text += "\n" + words.joined(separator: " · ") }
		guard let explanation = resolution.explanation else { return text }
		return text + "\n\n" + explanation
	}

	/// The status, except that a done session nothing runs doesn't show its unanswered ask.
	private var shownStatus: SessionProcessStatus? {
		metadata.isDone && status.owner == nil && status.phase == .waitingForYou ? nil : status
	}
}

/// The title, then the Mac capsule for another Mac's session (a `NodeFilterButton` when the row has a workspace to
/// filter) and a small secondary pin when pinned.
struct SessionTitleLine: View {
	let session: SessionSummary
	let metadata: SessionMetadata
	let nodeFilter: Workspace?
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		HStack(alignment: .firstTextBaseline) {
			Text(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
				.lineLimit(1)
				.truncationMode(.tail)
				.foregroundStyle(metadata.isDone || session.remote?.isConnected == false ? .secondary : .primary)
			Spacer(minLength: 0)
			if let remote = session.remote, let nodeFilter {
				NodeFilterButton(remote: remote, workspace: nodeFilter)
			} else if let remote = session.remote {
				NodeBadge(remote: remote)
			}
			if metadata.isPinned {
				Image(systemName: "pin.fill")
					.font(.caption2)
					.foregroundStyle(.secondary)
					.help("Pinned")
					.accessibilityLabel("Pinned")
			}
		}
	}
}
