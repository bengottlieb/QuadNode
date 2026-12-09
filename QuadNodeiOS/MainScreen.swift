import SwiftUI
import QuadUI

/// The sessions on the user's Macs, then the selected one's transcript (or the status board); one column on a folded
/// iPhone, side by side when there's room. The board's columns need that room, so its button shows only then; folding
/// the phone with the board open closes it. Follow Live Sessions (beside the transcript's view picker) also works only
/// side by side.
struct MainScreen: View {
	let workspace: Workspace
	@State private var showsBoard = false
	@State private var showsSettings = false
	@Environment(\.horizontalSizeClass) private var sizeClass

	var body: some View {
		NavigationSplitView {
			SessionSidebar(workspace: workspace)
				.navigationTitle("Sessions")
				.toolbar {
					ToolbarItem(placement: .topBarLeading) {
						Button("Settings", systemImage: "gear") { showsSettings = true }
					}
					if sizeClass == .regular {
						ToolbarItem(placement: .topBarTrailing) {
							Toggle("Board", systemImage: "rectangle.split.3x1", isOn: $showsBoard)
						}
					}
				}
		} detail: {
			WorkspaceDetail(workspace: workspace, showsBoard: $showsBoard)
				.toolbar {
					if sizeClass == .regular {
						ToolbarItem { FollowLiveToggle() }
					}
				}
		}
		.followsLiveSessions(workspace, isAvailable: sizeClass == .regular)
		.onChange(of: sizeClass) { _, size in
			if size != .regular { showsBoard = false }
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
