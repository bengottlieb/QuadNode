import SwiftUI
import QuadUI
import SharedSettings

/// Root window: sessions sidebar and the selected session or hosted session, or the status board. Showing the board
/// hides the sidebar (reopening it by hand is left alone); hiding the board brings back the sidebar as it was,
/// unless it closed because a session was opened from it.
struct MainScreen: View {
	let workspace: Workspace
	@State private var newSession: NewSessionKind?
	@Setting(ShowsBoardSetting.self) private var showsBoard
	@Setting(ShowsInspectorSetting.self) private var showsInspector
	@State private var columnVisibility = NavigationSplitViewVisibility.automatic
	@State private var sidebarBeforeBoard = NavigationSplitViewVisibility.automatic
	@State private var selectionWhenBoardOpened: SidebarSelection?
	@State private var sidebarHiddenByBoard = false
	@ScaledMetric private var sidebarWidth = 260
	@ScaledMetric private var inspectorWidth = 280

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
				.navigationSplitViewColumnWidth(min: sidebarWidth * 0.7, ideal: sidebarWidth)
		} detail: {
			WorkspaceDetail(workspace: workspace, showsBoard: $showsBoard)
				.inspector(isPresented: $showsInspector) {
					StatusInspector(workspace: workspace)
						.inspectorColumnWidth(min: inspectorWidth * 0.8, ideal: inspectorWidth)
				}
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
		.overlay {
			OpenQuicklyOverlay(workspace: workspace)
		}
		.toolbar {
			MainToolbar(workspace: workspace, newSession: $newSession, showsBoard: $showsBoard, showsInspector: $showsInspector)
		}
		.modifier(NavigationRecording(workspace: workspace, showsBoard: $showsBoard))
		.modifier(NewSessionPicker(workspace: workspace, request: $newSession))
	}
}

/// Back and Forward, New Session and New Session in Worktree… (pick a folder), Stop Session for the selected running hosted session, Resume Here / Fork (and Open in Desktop App) for the selected stored
/// session (Take Over when another app owns it), and the status board and status inspector toggles.
struct MainToolbar: ToolbarContent {
	let workspace: Workspace
	@Binding var newSession: NewSessionKind?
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
			Button("New Session", systemImage: "plus.bubble") { newSession = .plain }
				.keyboardShortcut("n")
			Button("New Session in Worktree…", systemImage: "plus.square.on.square") { newSession = .worktree }
				.help("Start a session in a new git worktree of a project")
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
