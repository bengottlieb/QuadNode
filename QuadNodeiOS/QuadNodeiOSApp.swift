import SwiftUI
import QuadLink
import QuadSessions
import QuadUI

/// The iOS remote client: lists, follows and controls the sessions on the user's Macs. Nothing runs or is read here;
/// the sessions come over the local network and iCloud (`NodeLink`), which is always on.
@main
struct QuadNodeiOSApp: App {
	@State private var workspace = QuadNodeiOSApp.makeWorkspace()

	var body: some Scene {
		WindowGroup {
			MainScreen(workspace: workspace)
		}
	}

	/// No local sessions (`RemoteOnlySessionStore`); the node id is minted once into Application Support, since an
	/// iPhone has no Mac hardware identifier to derive it from.
	private static func makeWorkspace() -> Workspace {
		#if DEBUG
			// `-demo`: the Mac app's fixtures, for checking layouts without a Mac to reach.
			if ProcessInfo.processInfo.arguments.contains("-demo") { return .demo() }
		#endif
		let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
		let nodeLink = NodeLink(identity: .thisMac(), appVersion: version)
		let workspace = Workspace(store: RemoteOnlySessionStore(), metadata: .standard(), nodeLink: nodeLink)
		nodeLink.start()
		return workspace
	}
}
