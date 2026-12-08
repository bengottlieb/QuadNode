import SwiftUI
import QuadUI

/// The sessions on the user's Macs, then the selected one's transcript (or the status board); one column on a folded
/// iPhone, side by side when there's room.
struct MainScreen: View {
	let workspace: Workspace
	@State private var showsBoard = false
	@State private var showsSettings = false

	var body: some View {
		NavigationSplitView {
			SessionSidebar(workspace: workspace)
				.navigationTitle("Sessions")
				.toolbar {
					ToolbarItem(placement: .topBarLeading) {
						Button("Settings", systemImage: "gear") { showsSettings = true }
					}
					ToolbarItem(placement: .topBarTrailing) {
						Toggle("Board", systemImage: "rectangle.split.3x1", isOn: $showsBoard)
					}
				}
		} detail: {
			WorkspaceDetail(workspace: workspace, showsBoard: $showsBoard)
		}
		.sheet(isPresented: $showsSettings) {
			SettingsSheet(workspace: workspace)
		}
	}
}

/// The remote client's settings in a sheet with a Done button.
struct SettingsSheet: View {
	let workspace: Workspace
	@Environment(\.dismiss) private var dismiss

	var body: some View {
		NavigationStack {
			if let nodeLink = workspace.nodeLink {
				RemoteClientSettingsScreen(nodeLink: nodeLink)
					.navigationTitle("Settings")
					.toolbar {
						ToolbarItem(placement: .confirmationAction) {
							Button("Done") { dismiss() }
						}
					}
			}
		}
	}
}
