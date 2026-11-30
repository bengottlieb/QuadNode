import SwiftUI
import QuadSessions

/// A stored session: title with pinned / done marks, last activity, cost, Live / Running badges, then branch and tags.
/// Done sessions are dimmed.
struct SessionRow: View {
	let session: SessionSummary
	let metadata: SessionMetadata
	/// The branch isn't already shown by an enclosing branch group.
	let showsBranch: Bool
	let isRunningHere: Bool

	var body: some View {
		VStack(alignment: .leading) {
			HStack(alignment: .firstTextBaseline) {
				Text(session.displayTitle)
					.lineLimit(2)
					.foregroundStyle(metadata.isDone ? .secondary : .primary)
				Spacer(minLength: 0)
				SessionMarks(metadata: metadata)
			}
			SessionStatusLine(session: session, isRunningHere: isRunningHere)
			if showsBranch && session.gitBranch != nil || !metadata.tags.isEmpty {
				SessionBranchAndTags(branch: showsBranch ? session.gitBranch : nil, tags: metadata.tags)
			}
		}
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

/// Relative time, cost, and Live / Running badges.
struct SessionStatusLine: View {
	let session: SessionSummary
	let isRunningHere: Bool

	var body: some View {
		HStack {
			Text(session.modified, format: .relative(presentation: .named))
			if let cost = session.costUSD {
				Text(cost, format: .currency(code: "USD"))
					.monospacedDigit()
			}
			if session.isReadOnly, !isRunningHere {
				SessionBadge(title: "Live", color: .green)
					.help("Running in another process — read only")
			}
			if isRunningHere {
				SessionBadge(title: "Running", color: .accentColor)
					.help("Running in QuadNode")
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
