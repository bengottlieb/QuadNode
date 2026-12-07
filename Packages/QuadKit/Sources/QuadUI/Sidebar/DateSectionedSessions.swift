import SwiftUI
import QuadSessions

/// Group By Session: every listed session in one flat list under date headers, newest first, each row naming its
/// project and branch.
struct DateSectionedSessions: View {
	let sessions: [SessionSummary]
	let workspace: Workspace

	var body: some View {
		ForEach(SessionDateSections(sessions: sessions, now: .now, calendar: .current).sections) { section in
			Section(section.bucket.title) {
				ForEach(section.sessions) { session in
					SessionListRow(session: session, showsBranch: true, project: workspace.project(for: session), workspace: workspace)
				}
			}
		}
	}
}
