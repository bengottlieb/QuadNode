import SwiftUI
import QuadSessions
import QuadUI

@main
struct QuadNodeApp: App {
	@State private var workspace: Workspace
	/// Mirrors every session's status in the Dock tile.
	@State private var dockTile: DockTileController

	init() {
		let workspace = QuadNodeApp.makeWorkspace()
		_workspace = State(initialValue: workspace)
		_dockTile = State(initialValue: DockTileController(workspace: workspace))
	}

	var body: some Scene {
		WindowGroup("QuadNode") {
			MainScreen(workspace: workspace)
				.task { dockTile.start() }
		}
		.commands {
			SessionCommands(workspace: workspace)
		}
		Settings {
			SettingsScreen()
		}
	}

	/// One store for the app's lifetime (it caches session summaries). Debug builds: `-demo` replays
	/// fixtures instead of reading `~/.claude` and running the CLI.
	private static func makeWorkspace() -> Workspace {
		let arguments = ProcessInfo.processInfo.arguments
		#if DEBUG
			// `-demoGuardOff`: the demo treats the session guard as not installed.
			if arguments.contains("-demo") { return .demo(guardInstalled: !arguments.contains("-demoGuardOff")) }
		#endif
		let workspace = Workspace(store: LocalSessionStore(), codexHistory: CodexHistoryClient(), metadata: .standard())
		#if DEBUG
			// `-openNewSession <folder>`: start a hosted session there without the folder picker (end-to-end testing).
			if let index = arguments.firstIndex(of: "-openNewSession"), arguments.indices.contains(index + 1) {
				workspace.startSession(in: URL(filePath: arguments[index + 1]))
			}
		#endif
		return workspace
	}
}
