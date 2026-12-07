import SwiftUI
import QuadUI
import SharedSettings

/// Root window: sessions sidebar and the selected session or hosted session, or the status board.
struct MainScreen: View {
	let workspace: Workspace
	@State private var isChoosingFolder = false
	@Setting(ShowsBoardSetting.self) private var showsBoard
	@Setting(ShowsInspectorSetting.self) private var showsInspector
	@ScaledMetric private var sidebarWidth = 260
	@ScaledMetric private var inspectorWidth = 280

	var body: some View {
		NavigationSplitView {
			SessionSidebar(workspace: workspace)
				.navigationSplitViewColumnWidth(min: sidebarWidth * 0.7, ideal: sidebarWidth)
		} detail: {
			WorkspaceDetail(workspace: workspace, showsBoard: $showsBoard)
				.inspector(isPresented: $showsInspector) {
					StatusInspector(workspace: workspace)
						.inspectorColumnWidth(min: inspectorWidth * 0.8, ideal: inspectorWidth)
				}
		}
		.overlay {
			OpenQuicklyOverlay(workspace: workspace)
		}
		.toolbar {
			MainToolbar(workspace: workspace, isChoosingFolder: $isChoosingFolder, showsBoard: $showsBoard, showsInspector: $showsInspector)
		}
		.modifier(NavigationRecording(workspace: workspace, showsBoard: $showsBoard))
		.fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
			if case .success(let folder) = result { workspace.startSession(in: folder) }
		}
		.fileDialogMessage("Choose the folder the new session works in")
		.fileDialogConfirmationLabel("Start Session")
	}
}

/// Back and Forward, New Session (pick a folder), Stop Session for the selected running hosted session, Resume Here / Fork (and Open in Desktop App) for the selected stored
/// session (Take Over when another app owns it), and the status board and status inspector toggles.
struct MainToolbar: ToolbarContent {
	let workspace: Workspace
	@Binding var isChoosingFolder: Bool
	@Binding var showsBoard: Bool
	@Binding var showsInspector: Bool

	var body: some ToolbarContent {
		ToolbarItemGroup(placement: .navigation) {
			NavigationButtons(workspace: workspace, showsBoard: $showsBoard)
		}
		ToolbarItem(placement: .navigation) {
			Toggle("Board", systemImage: "rectangle.split.3x1", isOn: $showsBoard)
				.keyboardShortcut("b")
				.help("Show the status board (⌘B)")
		}
		ToolbarItemGroup(placement: .primaryAction) {
			Button("New Session", systemImage: "plus.bubble") { isChoosingFolder = true }
				.keyboardShortcut("n")
			StopSessionButton(workspace: workspace, hosted: workspace.selectedHostedSession)
				.keyboardShortcut("w", modifiers: [.command, .shift])
			if let session = workspace.selectedSession, session.owner != nil, session.provider == .claude, workspace.hostedSession(for: session) == nil {
				TakeOverButton(workspace: workspace, session: session)
			} else if workspace.selectedSession.map({ $0.provider == .claude }) ?? true {
				Button("Fork", systemImage: "arrow.triangle.branch") { resume(fork: true) }
					.disabled(!workspace.canContinue(workspace.selectedSession))
				Button("Resume Here", systemImage: "play") { resume(fork: false) }
					.disabled(!workspace.canContinue(workspace.selectedSession))
			}
			if let session = workspace.selectedSession {
				ShowInDesktopAppButton(workspace: workspace, session: session)
			}
			Toggle("Status", systemImage: "gauge.with.dots.needle.33percent", isOn: $showsInspector)
				.keyboardShortcut("i", modifiers: [.command, .option])
				.help("Show the session's status (⌥⌘I)")
		}
	}

	private func resume(fork: Bool) {
		guard let session = workspace.selectedSession else { return }
		Task { await workspace.resume(session, fork: fork) }
	}
}
