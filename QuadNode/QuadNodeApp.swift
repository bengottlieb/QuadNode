import SwiftUI
import SharedSettings
import QuadLink
import QuadSessions
import QuadUI

@main
struct QuadNodeApp: App {
	@State private var workspace: Workspace
	/// Mirrors every session's status in the Dock tile.
	@State private var dockTile: DockTileController
	/// The release notes sheet: once after an update, and from the app menu.
	@State private var whatsNew = WhatsNew()

	init() {
		let workspace = QuadNodeApp.makeWorkspace()
		_workspace = State(initialValue: workspace)
		_dockTile = State(initialValue: DockTileController(workspace: workspace))
		workspace.nodeLink?.applySharingSetting()
		// The workspace stays current with every window closed (the menu bar item and Dock tile read it).
		workspace.startBackgroundWork()
	}

	var body: some Scene {
		WindowGroup("QuadNode", id: MainWindow.id) {
			MainScreen(workspace: workspace)
				.task { dockTile.start() }
				.modifier(WhatsNewLaunchCheck(whatsNew: whatsNew))
		}
		.commands {
			WhatsNewCommands(whatsNew: whatsNew)
			SessionCommands(workspace: workspace)
			OpenQuicklyCommands(workspace: workspace)
		}
		Window("What’s New", id: WhatsNew.windowID) {
			WhatsNewScreen(whatsNew: whatsNew)
		}
		.windowResizability(.contentMinSize)
		.restorationBehavior(.disabled)
		Settings {
			SettingsScreen(nodeLink: workspace.nodeLink)
		}
		NeedsYouMenuBar(workspace: workspace)
	}

	/// One store for the app's lifetime (it caches session summaries). Debug builds: `-demo` replays
	/// fixtures instead of reading `~/.claude` and running the CLI.
	private static func makeWorkspace() -> Workspace {
		let arguments = ProcessInfo.processInfo.arguments
		#if DEBUG
			// `-demoGuardOff`: the demo treats the session guard as not installed.
			if arguments.contains("-demo") { return .demo(guardInstalled: !arguments.contains("-demoGuardOff")) }
		#endif
		let workspace = Workspace(store: LocalSessionStore(), codexHistory: CodexHistoryClient(), metadata: .standard(), nodeLink: makeNodeLink())
		// Moving sessions between Macs keeps its temporary files in the node folder (before the link starts).
		workspace.enableMoves(nodeDirectory: nodeDirectory ?? NodeIdentityStore.defaultDirectory)
		// Other Macs follow Codex sessions through feed files in the node folder.
		workspace.enableCodexFeeds(nodeDirectory: nodeDirectory ?? NodeIdentityStore.defaultDirectory)
		workspace.refreshOutdatedGuardHelper()
		#if DEBUG
			// `-openNewSession <folder>`: start a hosted session there without the folder picker (end-to-end testing).
			if let index = arguments.firstIndex(of: "-openNewSession"), arguments.indices.contains(index + 1) {
				workspace.startSession(in: URL(filePath: arguments[index + 1]))
			}
		#endif
		return workspace
	}

	/// Debug builds: `QUADNODE_NODE_DIRECTORY`, a test instance's own node folder (see `makeNodeLink()`); release builds
	/// ignore it.
	private static var nodeDirectory: URL? {
		#if DEBUG
			ProcessInfo.processInfo.environment["QUADNODE_NODE_DIRECTORY"].map { URL(filePath: $0, directoryHint: .isDirectory) }
		#else
			nil
		#endif
	}

	/// The link to the user's other Macs, with this app's version. The node id is derived from this Mac and user
	/// (`NodeIdentityStore.thisMac()`), so every instance is the same node. Debugging on one Mac (debug builds only):
	/// `QUADNODE_NODE_DIRECTORY=<folder>` makes a test instance, with a node id minted into that folder and marked as
	/// running on this Mac (`NodeIdentityStore.testInstance(directory:)`), so it's another node that only instances on
	/// this Mac list. Launch that instance with `--args -nearby.network.installationID <new UUID>` too: both instances
	/// share Nearby's installation id (in the app's defaults) and would otherwise ignore each other. `-noNearby` keeps the
	/// local network off, so two such instances reach each other only through iCloud. Such an instance stays out of iCloud
	/// unless launched with `-nodes.testInstanceUsesCloud YES`: its throwaway id's record would linger.
	private static func makeNodeLink() -> NodeLink {
		let directory = nodeDirectory
		let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
		#if DEBUG
			let nearby = !ProcessInfo.processInfo.arguments.contains("-noNearby")
		#else
			let nearby = true
		#endif
		let cloud = directory == nil || TestInstanceUsesCloudSetting.sharedValue
		return NodeLink(identity: directory.map(NodeIdentityStore.testInstance(directory:)) ?? .thisMac(), appVersion: version, nearby: nearby, cloud: cloud)
	}
}
