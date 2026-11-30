import SwiftUI
import QuadSessions

/// Chats running in QuadNode, then stored sessions grouped by project folder, newest first.
public struct SessionSidebar: View {
	@Bindable var workspace: Workspace

	public init(workspace: Workspace) {
		self.workspace = workspace
	}

	public var body: some View {
		List(selection: $workspace.selection) {
			if !workspace.chats.isEmpty {
				Section("Running in QuadNode") {
					ForEach(workspace.chats) { chat in
						RunningChatRow(chat: chat, workspace: workspace)
							.tag(SidebarSelection.chat(chat.id))
					}
				}
			}
			ForEach(workspace.groups) { group in
				Section {
					ForEach(group.sessions) { session in
						SessionRow(session: session, isRunningHere: workspace.chat(for: session)?.isProcessRunning == true)
							.tag(SidebarSelection.session(session.id))
					}
				} header: {
					Text(group.name).help(group.path)
				}
			}
		}
		.searchable(text: $workspace.searchText, placement: .sidebar, prompt: "Search sessions")
		.overlay {
			SidebarPlaceholder(workspace: workspace)
		}
		.task {
			await workspace.refresh()
			await workspace.watchChanges()
		}
	}
}

/// Shown over the list when there's nothing to list: an error (with retry), no sessions, or no matches.
struct SidebarPlaceholder: View {
	let workspace: Workspace

	var body: some View {
		if let error = workspace.loadError, workspace.sessions.isEmpty {
			ContentUnavailableView {
				Label("Couldn't Load Sessions", systemImage: "exclamationmark.triangle")
			} description: {
				Text(error)
			} actions: {
				Button("Try Again") { Task { await workspace.refresh() } }
			}
		} else if workspace.groups.isEmpty, workspace.chats.isEmpty, !workspace.isLoading {
			if workspace.searchText.isEmpty {
				ContentUnavailableView("No Sessions", systemImage: "bubble.left.and.bubble.right")
			} else {
				ContentUnavailableView.search(text: workspace.searchText)
			}
		}
	}
}
