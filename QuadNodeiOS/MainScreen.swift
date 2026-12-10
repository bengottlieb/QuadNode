import SwiftUI
import QuadUI
import SharedSettings

/// The sessions on the user's Macs, then the selected one's transcript (or the status board); one column on a folded
/// iPhone, side by side when there's room. The board's columns need that room, so its button shows only then; folding
/// the phone with the board open, or launching folded, closes it; otherwise it stays open across launches. Follow Live Sessions (beside the transcript's view picker) also works only
/// side by side. Showing the board hides the sidebar (reopening it by hand is left alone; the Board toggle and Back/Forward
/// sit in the detail toolbar so they stay reachable); hiding the board brings back the sidebar as it was,
/// unless it closed because a session was opened from it.
struct MainScreen: View {
	let workspace: Workspace
	@Setting(ShowsBoardSetting.self) private var showsBoard
	@State private var showsSettings = false
	@State private var columnVisibility = NavigationSplitViewVisibility.automatic
	@State private var sidebarBeforeBoard = NavigationSplitViewVisibility.automatic
	@State private var selectionWhenBoardOpened: SidebarSelection?
	@State private var sidebarHiddenByBoard = false
	@Environment(\.horizontalSizeClass) private var sizeClass

	/// A board restored at launch starts with the sidebar already hidden: hiding it from the first `onChange` comes
	/// before the split view is set up, which then shows the sidebar anyway. Turning the board off brings it back.
	init(workspace: Workspace) {
		self.workspace = workspace
		let restoresBoard = ShowsBoardSetting.sharedValue
		_columnVisibility = State(initialValue: restoresBoard ? .detailOnly : .automatic)
		_sidebarHiddenByBoard = State(initialValue: restoresBoard)
	}

	var body: some View {
		NavigationSplitView(columnVisibility: $columnVisibility) {
			SessionSidebar(workspace: workspace)
				.navigationTitle("Sessions")
				.toolbar {
					ToolbarItem(placement: .topBarLeading) {
						Button("Settings", systemImage: "gear") { showsSettings = true }
					}
				}
		} detail: {
			WorkspaceDetail(workspace: workspace, showsBoard: $showsBoard)
				.toolbar {
					if sizeClass == .regular {
						ToolbarItem { FollowLiveToggle() }
						ToolbarItemGroup(placement: .topBarLeading) {
							NavigationButtons(workspace: workspace, showsBoard: $showsBoard)
						}
						ToolbarItem(placement: .topBarLeading) {
							Toggle("Board", systemImage: "rectangle.split.3x1", isOn: $showsBoard)
						}
					}
				}
		}
		.followsLiveSessions(workspace, isAvailable: sizeClass == .regular)
		.onChange(of: sizeClass, initial: true) { _, size in
			if size != .regular { showsBoard = false }
		}
		.onChange(of: showsBoard, initial: true) { _, isOn in
			if isOn {
				if !sidebarHiddenByBoard { sidebarBeforeBoard = columnVisibility }
				sidebarHiddenByBoard = true
				selectionWhenBoardOpened = workspace.selection
				columnVisibility = .detailOnly
			} else if workspace.selection == selectionWhenBoardOpened {
				columnVisibility = sidebarBeforeBoard
				sidebarHiddenByBoard = false
			}
		}
		.onChange(of: columnVisibility) { _, visibility in
			if visibility != .detailOnly { sidebarHiddenByBoard = false }
		}
		.modifier(NavigationRecording(workspace: workspace, showsBoard: $showsBoard))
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
