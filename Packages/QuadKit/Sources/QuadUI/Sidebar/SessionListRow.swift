import SwiftUI
import QuadSessions

/// A stored session's row in the list: selectable, with pin / done / tag actions, indented `depth` levels under the
/// session it was started from (`SessionNesting`).
struct SessionListRow: View {
	let session: SessionSummary
	let showsBranch: Bool
	/// Set when no project header encloses the row (the flat list).
	var project: ProjectKey? = nil
	var depth = 0
	let workspace: Workspace
	@ScaledMetric(relativeTo: .body) private var indent = 16

	var body: some View {
		let details = SessionRowDetails(project: project, branch: showsBranch ? session.gitBranch : nil, movedTo: workspace.givenUp(session)?.displayName, desktopLabels: workspace.desktopAppLabels(for: session))
		SessionRow(session: session, metadata: workspace.metadata.metadata(for: session.id), status: workspace.status(for: session), lane: workspace.sidebarLane(for: session), reason: workspace.attentionReason(for: session), details: details, nodeFilter: workspace, resolution: workspace.resolution(for: session))
			.padding(.leading, indent * CGFloat(depth))
			.tag(SidebarSelection.session(session.id))
			.contextMenu {
				SessionActionsMenu(session: session, workspace: workspace)
			}
	}
}
