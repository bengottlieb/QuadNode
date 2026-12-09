import SwiftUI
import QuadLink
import QuadSessions
import QuadUI

/// The iOS remote client: lists, follows and controls the sessions on the user's Macs. Nothing runs or is read here;
/// the sessions come over the local network and iCloud (`NodeLink`), which is on while the app is in front.
@main
struct QuadNodeiOSApp: App {
	@State private var workspace = QuadNodeiOSApp.makeWorkspace()
	@State private var lifecycle: Task<Void, Never>?
	@Environment(\.scenePhase) private var scenePhase

	var body: some Scene {
		WindowGroup {
			MainScreen(workspace: workspace)
		}
		.onChange(of: scenePhase) { _, phase in follow(phase) }
	}

	/// iOS suspends a backgrounded app's sockets: Nearby's listener and browser fail, which stops its transport for good,
	/// and the connections die. So the link stops in the background and starts afresh on coming back, one after the
	/// other (`start()` does nothing while already started).
	private func follow(_ phase: ScenePhase) {
		guard let nodeLink = workspace.nodeLink, phase != .inactive else { return }
		let previous = lifecycle
		lifecycle = Task {
			await previous?.value
			if phase == .background { await nodeLink.stop() } else { nodeLink.start() }
		}
	}

	/// No local sessions (`RemoteOnlySessionStore`); the node id is minted once into Application Support, since an
	/// iPhone has no Mac hardware identifier to derive it from.
	private static func makeWorkspace() -> Workspace {
		#if DEBUG
			// `-demo`: the Mac app's fixtures, for checking layouts without a Mac to reach.
			if ProcessInfo.processInfo.arguments.contains("-demo") { return started(.demo()) }
		#endif
		let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
		let nodeLink = NodeLink(identity: .thisMac(), appVersion: version)
		let workspace = Workspace(store: RemoteOnlySessionStore(), metadata: .standard(), nodeLink: nodeLink)
		nodeLink.start()
		return started(workspace)
	}

	/// The workspace with its app-lifetime loops running (the session list, other Macs' sessions, statuses).
	private static func started(_ workspace: Workspace) -> Workspace {
		workspace.startBackgroundWork()
		return workspace
	}
}
