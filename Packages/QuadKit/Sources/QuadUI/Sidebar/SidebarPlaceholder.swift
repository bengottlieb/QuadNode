import SwiftUI

/// Shown over the list when there's nothing to list: an error (with retry), no sessions, or nothing matching the filter.
struct SidebarPlaceholder: View {
	let workspace: Workspace
	/// The filtered session tree is empty.
	let isEmpty: Bool

	var body: some View {
		if let error = workspace.loadError, workspace.sessions.isEmpty {
			ContentUnavailableView {
				Label("Couldn't Load Sessions", systemImage: "exclamationmark.triangle")
			} description: {
				Text(error)
			} actions: {
				Button("Try Again") { Task { await workspace.refresh() } }
			}
		} else if isEmpty, workspace.hostedSessions.isEmpty, !workspace.isLoading, !workspace.isLoadingCodexHistory {
			if workspace.filter.isEmpty {
				ContentUnavailableView("No Sessions", systemImage: "bubble.left.and.bubble.right")
			} else if !workspace.hasNarrowingFilter {
				ContentUnavailableView.search(text: workspace.filter.searchText)
			} else {
				ContentUnavailableView {
					Label("No Matching Sessions", systemImage: "line.3.horizontal.decrease.circle")
				} actions: {
					Button("Clear Filters") { workspace.clearNarrowingFilter() }
				}
			}
		}
	}
}
