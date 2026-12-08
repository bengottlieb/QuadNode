import SwiftUI
import QuadModels
import QuadSessions

/// One project: a collapsible section listing its branches, or its sessions directly when it has one branch.
struct ProjectSection: View {
	let project: SessionTree.Project
	@Binding var expansion: SidebarExpansion
	/// The collapsible rows the list already holds (`SessionTree.disclosureIDs` as of the previous update).
	let listed: Set<String>
	let workspace: Workspace

	var body: some View {
		Section(isExpanded: isExpanded(project.id)) {
			if project.listsSessionsDirectly {
				ForEach(project.directSessions) { session in
					SessionListRow(session: session, showsBranch: true, workspace: workspace)
				}
			} else {
				ForEach(project.branches) { branch in
					DisclosureGroup(isExpanded: isExpanded(branch.id)) {
						ForEach(branch.sessions) { session in
							SessionListRow(session: session, showsBranch: false, workspace: workspace)
						}
					} label: {
						BranchLabel(branch: branch, changes: workspace.pendingChanges(of: branch.sessions, includesRemote: false))
					}
				}
			}
		} header: {
			let sessions = project.branches.flatMap(\.sessions)
			ProjectHeader(project: project, attention: workspace.attention(of: sessions), changes: workspace.pendingChanges(of: sessions))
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

/// A branch group's label, subordinate to the project: regular weight, secondary, small symbol, and the pending changes of
/// its working copies on this Mac.
struct BranchLabel: View {
	let branch: SessionTree.Branch
	let changes: PendingChanges?

	var body: some View {
		HStack {
			Label {
				Text(branch.name)
					.lineLimit(1)
					.truncationMode(.middle)
			} icon: {
				Image(systemName: "arrow.triangle.branch")
					.imageScale(.small)
					.foregroundStyle(.secondary)
			}
			PendingChangesMarker(changes: changes)
			Spacer()
			Text(branch.count, format: .number)
				.monospacedDigit()
		}
		.font(.callout)
		.foregroundStyle(.secondary)
	}
}

/// A stored session's row in the list: selectable, with pin / done / tag actions.
struct SessionListRow: View {
	let session: SessionSummary
	let showsBranch: Bool
	/// Set when no project header encloses the row (the flat list).
	var project: ProjectKey? = nil
	let workspace: Workspace

	var body: some View {
		SessionRow(session: session, metadata: workspace.metadata.metadata(for: session.id), showsBranch: showsBranch, status: workspace.status(for: session), desktopLabels: workspace.desktopAppLabels(for: session), project: project)
			.tag(SidebarSelection.session(session.id))
			.contextMenu {
				SessionActionsMenu(session: session, workspace: workspace)
			}
	}
}
