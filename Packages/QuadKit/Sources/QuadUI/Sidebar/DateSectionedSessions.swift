import SwiftUI
import QuadSessions

/// Group By Session: every listed session in one flat list under date headers, newest first (a session started from another right after it, indented), each row naming its
/// project and branch.
struct DateSectionedSessions: View {
	let sessions: [SessionSummary]
	let workspace: Workspace

	var body: some View {
		ForEach(SessionDateSections(sessions: sessions, now: .now, calendar: .current).sections) { section in
			Section(section.bucket.title) {
				ForEach(SessionNesting.rows(section.sessions)) { row in
					SessionListRow(session: row.session, showsBranch: true, project: workspace.project(for: row.session), depth: row.depth, workspace: workspace)
				}
			}
		}
	}
}
