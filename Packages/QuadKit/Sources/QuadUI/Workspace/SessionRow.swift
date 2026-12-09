import SwiftUI
import SharedSettings
import QuadSessions

/// A stored session: title with Hidden / Archived labels, the Mac it's on (another Mac's) and unresolved / pinned / done marks, last
/// activity, cost, the phase indicator, then project (in the flat list), branch and tags. Done sessions, and those of a Mac not connected now, are dimmed.
struct SessionRow: View {
	let session: SessionSummary
	let metadata: SessionMetadata
	/// The branch isn't already shown by an enclosing branch group.
	let showsBranch: Bool
	let status: SessionProcessStatus
	/// The desktop app profiles the session belongs to (empty unless there's more than one profile).
	var desktopLabels: [String] = []
	/// Shown when no project header encloses the row.
	var project: ProjectKey? = nil
	/// The Mac this Mac gave the session up to (`Workspace.givenUp`).
	var movedTo: String? = nil
	/// The workspace whose sidebar filter the Mac capsule toggles; nil: the capsule is a plain label.
	var nodeFilter: Workspace? = nil
	/// Shows the unresolved mark when unresolved (`Workspace.resolution(for:)`), and why as the row's tooltip.
	var resolution: SessionResolution = .resolved
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		VStack(alignment: .leading) {
			HStack(alignment: .firstTextBaseline) {
				Text(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
					.lineLimit(2)
					.foregroundStyle(metadata.isDone || session.remote?.isConnected == false ? .secondary : .primary)
				Spacer(minLength: 0)
				if metadata.isHidden {
					Text("Hidden")
						.font(.caption)
						.foregroundStyle(.secondary)
						.help("Hidden in QuadNode")
				}
				if session.isArchived {
					Text("Archived")
						.font(.caption)
						.foregroundStyle(.secondary)
						.help("Archived in the desktop app")
				}
				if let movedTo {
					MovedAwayBadge(nodeName: movedTo)
				}
				DesktopAppBadges(labels: desktopLabels)
				if let remote = session.remote, let nodeFilter {
					NodeFilterButton(remote: remote, workspace: nodeFilter)
				} else if let remote = session.remote {
					NodeBadge(remote: remote)
				}
				SessionMarks(metadata: metadata, resolution: resolution)
			}
			SessionStatusLine(session: session, status: shownStatus)
			if project != nil || showsBranch && session.gitBranch != nil || !metadata.tags.isEmpty {
				SessionBranchAndTags(project: project, branch: showsBranch ? session.gitBranch : nil, tags: metadata.tags)
			}
		}
		.help(resolution.explanation ?? "")
	}

	/// The status, except that a done session nothing runs doesn't show its unanswered ask.
	private var shownStatus: SessionProcessStatus? {
		metadata.isDone && status.owner == nil && status.phase == .waitingForYou ? nil : status
	}
}

/// Unresolved, pinned and done indicators.
struct SessionMarks: View {
	let metadata: SessionMetadata
	var resolution: SessionResolution = .resolved

	var body: some View {
		HStack {
			UnresolvedMark(resolution: resolution)
			if metadata.isPinned {
				Image(systemName: "pin.fill")
					.foregroundStyle(.orange)
					.help("Pinned")
			}
			if metadata.isDone {
				Image(systemName: SessionBoardStatus.done.symbolName)
					.foregroundStyle(.secondary)
					.help("Done")
			}
		}
		.font(.caption)
	}
}

/// The project and branch (when the row has to show them) and tag capsules.
struct SessionBranchAndTags: View {
	var project: ProjectKey? = nil
	let branch: String?
	let tags: Set<String>

	var body: some View {
		HStack {
			if let project {
				Label(project.displayName, systemImage: project.symbolName)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.truncationMode(.middle)
			}
			if let branch {
				Label(branch, systemImage: "arrow.triangle.branch")
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.truncationMode(.middle)
			}
			ForEach(tags.sorted(), id: \.self) { tag in
				SessionBadge(title: tag, color: .teal)
			}
		}
		.font(.caption)
		.labelStyle(.titleAndIcon)
	}
}
