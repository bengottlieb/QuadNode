import SwiftUI
import QuadModels
import QuadSessions

/// One project: a collapsible section listing its sessions, newest first, each row naming its branch.
struct ProjectSection: View {
	let project: SessionTree.Project
	@Binding var expansion: SidebarExpansion
	/// The collapsible rows the list already holds (`SessionTree.disclosureIDs` as of the previous update).
	let listed: Set<String>
	let workspace: Workspace

	var body: some View {
		Section(isExpanded: isExpanded(project.id)) {
			ForEach(SessionNesting.rows(project.sessions)) { row in
				SessionListRow(session: row.session, showsBranch: true, depth: row.depth, workspace: workspace)
			}
		} header: {
			ProjectHeader(project: project, attention: workspace.attention(of: project.sessions), changes: workspace.pendingChanges(of: project.sessions))
		}
	}

	/// A row new to the list is inserted collapsed and expands on the next update. Inserted expanded, the macOS list
	/// expands it later, animated and outside its update batch; any update landing during that animation leaves stray
	/// row views behind and the list stops updating (overlapping rows, sections that won't expand).
	private func isExpanded(_ id: String) -> Binding<Bool> {
		Binding { listed.contains(id) && expansion.isExpanded(id) } set: { expansion.set(id, expanded: $0) }
	}
}

/// The most prominent level: project name in primary semibold, with its count as a badge right after it
/// (not at the trailing edge, where the scroll indicator and the section's collapse button sit). The icon carries the
/// project's aggregate badge (needs you, else running); its working copies' pending changes (on any node) follow the count.
struct ProjectHeader: View {
	let project: SessionTree.Project
	let attention: SessionAttention
	let changes: PendingChanges?

	var body: some View {
		HStack {
			Label {
				Text(project.key.displayName)
			} icon: {
				Image(systemName: project.symbolName)
					.overlay(alignment: .bottomTrailing) {
						AttentionIcon(attention: attention)
							.font(.caption2)
							.help(attention.summary ?? "")
					}
			}
				.font(.headline)
				.foregroundStyle(.primary)
				.lineLimit(1)
			SessionBadge(title: project.count.formatted(), color: .secondary)
			PendingChangesMarker(changes: changes)
		}
		.help(project.key.help)
	}
}
