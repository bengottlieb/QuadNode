import SwiftUI
import QuadSessions

/// A stored session: title with Hidden / Archived labels and pinned / done marks, last activity, cost, the phase indicator, then branch and tags.
/// Done sessions are dimmed.
struct SessionRow: View {
	let session: SessionSummary
	let metadata: SessionMetadata
	/// The branch isn't already shown by an enclosing branch group.
	let showsBranch: Bool
	let status: SessionProcessStatus
	/// The desktop app profiles the session belongs to (empty unless there's more than one profile).
	var desktopLabels: [String] = []

	var body: some View {
		VStack(alignment: .leading) {
			HStack(alignment: .firstTextBaseline) {
				Text(session.displayTitle)
					.lineLimit(2)
					.foregroundStyle(metadata.isDone ? .secondary : .primary)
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
				DesktopAppBadges(labels: desktopLabels)
				SessionMarks(metadata: metadata)
			}
			SessionStatusLine(session: session, status: shownStatus)
			if showsBranch && session.gitBranch != nil || !metadata.tags.isEmpty {
				SessionBranchAndTags(branch: showsBranch ? session.gitBranch : nil, tags: metadata.tags)
			}
		}
	}

	/// The status, except that a done session nothing runs doesn't show its unanswered ask.
	private var shownStatus: SessionProcessStatus? {
		metadata.isDone && status.owner == nil && status.phase == .waitingForYou ? nil : status
	}
}

/// Pinned and done indicators.
struct SessionMarks: View {
	let metadata: SessionMetadata

	var body: some View {
		HStack {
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

/// Provider, the phase icon (text in its tooltip), relative time and cost.
struct SessionStatusLine: View {
	let session: SessionSummary
	let status: SessionProcessStatus?

	var body: some View {
		HStack {
			Text(session.provider.displayName)
			if session.provider == .claude, let status {
				PhaseBadge(status: status)
				OpenAppsBadge(apps: status.openApps)
			}
			Text(session.modified, format: .relative(presentation: .named))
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

/// The branch (when the row has to show it) and tag capsules.
struct SessionBranchAndTags: View {
	let branch: String?
	let tags: Set<String>

	var body: some View {
		HStack {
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
