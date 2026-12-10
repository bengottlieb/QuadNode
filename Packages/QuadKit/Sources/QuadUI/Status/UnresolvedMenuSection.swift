import SwiftUI
import QuadSessions

/// The first line of a session's context menu while it's unresolved: why, in a short non-interactive line
/// ("Unresolved: uncommitted changes in QuadNode"); nothing when it's resolved.
struct UnresolvedMenuSection: View {
	let session: SessionSummary
	let workspace: Workspace

	var body: some View {
		let project = workspace.project(for: session)
		if let reason = workspace.resolution(for: session).reason(in: project.kind == .scratch ? nil : project.displayName) {
			Section {
				Label(reason, systemImage: SessionStateStyle.unresolved.symbolName)
			}
		}
	}
}
