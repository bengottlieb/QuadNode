import SwiftUI
import QuadUI

/// Root window: sessions sidebar and the selected session or chat, or the status board.
struct MainScreen: View {
	let workspace: Workspace
	@State private var isChoosingFolder = false
	@SceneStorage("showsBoard") private var showsBoard = false
	@ScaledMetric private var sidebarWidth = 260

	var body: some View {
		NavigationSplitView {
			SessionSidebar(workspace: workspace)
				.navigationSplitViewColumnWidth(min: sidebarWidth * 0.7, ideal: sidebarWidth)
		} detail: {
			WorkspaceDetail(workspace: workspace, showsBoard: $showsBoard)
		}
		.toolbar {
			MainToolbar(workspace: workspace, isChoosingFolder: $isChoosingFolder, showsBoard: $showsBoard)
		}
		.onChange(of: workspace.selection) { showsBoard = false }
		.fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
			if case .success(let folder) = result { workspace.startSession(in: folder) }
		}
		.fileDialogMessage("Choose the folder the new session works in")
		.fileDialogConfirmationLabel("Start Session")
	}
}

/// New Session (pick a folder), Stop Session for the selected running chat, Resume / Fork for the selected stored
/// session, and the status board toggle.
struct MainToolbar: ToolbarContent {
	let workspace: Workspace
	@Binding var isChoosingFolder: Bool
	@Binding var showsBoard: Bool

	var body: some ToolbarContent {
		ToolbarItem(placement: .navigation) {
			Toggle("Board", systemImage: "rectangle.split.3x1", isOn: $showsBoard)
				.keyboardShortcut("b")
				.help("Show the status board (⌘B)")
		}
		ToolbarItemGroup(placement: .primaryAction) {
			Button("New Session", systemImage: "plus.bubble") { isChoosingFolder = true }
				.keyboardShortcut("n")
			StopChatButton(workspace: workspace, chat: workspace.selectedChat)
				.keyboardShortcut("w", modifiers: [.command, .shift])
			Button("Fork", systemImage: "arrow.triangle.branch") { resume(fork: true) }
				.disabled(!workspace.canContinue(workspace.selectedSession))
			Button("Resume", systemImage: "play") { resume(fork: false) }
				.disabled(!workspace.canContinue(workspace.selectedSession))
		}
	}

	private func resume(fork: Bool) {
		guard let session = workspace.selectedSession else { return }
		Task { await workspace.resume(session, fork: fork) }
	}
}
