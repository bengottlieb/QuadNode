import SwiftUI
import QuadSessions

/// The caption of a session that neither needs you nor runs: `SessionDetailsText`, then the rare extras
/// (`SessionRowExtras`). As space runs out it first drops the cost, then the extras' words (Hidden, Archived, Moved to…,
/// which stay in the row's tooltip: `SessionRowExtras.words`); after that project and branch share what's left,
/// middle-truncated, the branch first, and the time stays whole.
struct SessionDetailsCaption: View {
	let session: SessionSummary
	let status: SessionProcessStatus?
	let metadata: SessionMetadata
	let details: SessionRowDetails

	var body: some View {
		ViewThatFits(in: .horizontal) {
			SessionDetailsVariant(session: session, status: status, metadata: metadata, details: details, showsCost: true, showsWords: true)
			SessionDetailsVariant(session: session, status: status, metadata: metadata, details: details, showsCost: false, showsWords: true)
			SessionDetailsVariant(session: session, status: status, metadata: metadata, details: details, showsCost: false, showsWords: false)
		}
	}
}

/// One of `SessionDetailsCaption`'s steps.
struct SessionDetailsVariant: View {
	let session: SessionSummary
	let status: SessionProcessStatus?
	let metadata: SessionMetadata
	let details: SessionRowDetails
	let showsCost: Bool
	let showsWords: Bool

	var body: some View {
		HStack {
			SessionDetailsText(session: session, project: details.project, branch: details.branch, showsCost: showsCost)
			SessionRowExtras(session: session, status: status, metadata: metadata, details: details, showsWords: showsWords)
				.fixedSize()
		}
	}
}

/// "project · branch · 5 minutes ago · $1.20": the project and branch when given (middle-truncated, the project first,
/// so the branch stays recognisable), then the relative time, or for another Mac's session that isn't connected when it
/// was last seen, then the cost if known and shown. The time and cost never truncate.
struct SessionDetailsText: View {
	let session: SessionSummary
	let project: String?
	let branch: String?
	let showsCost: Bool

	init(session: SessionSummary, project: ProjectKey?, branch: String?, showsCost: Bool = true) {
		self.session = session
		self.project = project?.displayName
		self.branch = branch
		self.showsCost = showsCost
	}

	var body: some View {
		HStack(spacing: 0) {
			if let project {
				Text(project)
					.truncationMode(.middle)
				Text(" · ")
					.fixedSize()
			}
			if let branch {
				Text(branch)
					.truncationMode(.middle)
					.layoutPriority(1)
				Text(" · ")
					.fixedSize()
			}
			Group {
				if let remote = session.remote, !remote.isConnected {
					NodeLastSeen(remote: remote)
				} else {
					RelativeTimeText(date: session.modified)
				}
				if showsCost, let cost = session.costUSD {
					Text(" · \(cost.formatted(.currency(code: "USD")))")
						.monospacedDigit()
				}
			}
			.fixedSize()
			.layoutPriority(2)
		}
	}
}
