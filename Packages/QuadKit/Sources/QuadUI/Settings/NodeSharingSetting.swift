import Foundation
import QuadLink
import SharedSettings

/// "Share with my other Macs": publish this node's sessions to the user's other Macs on the local network and through
/// iCloud, and show theirs. Off until the user turns it on.
public struct ShareWithOtherMacsSetting: SettingsKey {
	public static let defaultValue = false
}

/// Lists another node's copy of a session this Mac also has (a second instance on this Mac, the one-Mac sharing
/// check). Off: the local row is the truth. No Settings UI; set it with `-nodes.showOwnSessionsFromOtherNodes YES`.
struct ShowOwnSessionsFromOtherNodesSetting: SettingsKey {
	static let defaultValue = false
	static var name: String { "nodes.showOwnSessionsFromOtherNodes" }
}

/// Lets a test instance (a debug build launched with `QUADNODE_NODE_DIRECTORY`, which mints its own node id) use iCloud. Off: such a
/// test instance stays on the local network only, so it doesn't leave a record under a throwaway id in iCloud. No
/// Settings UI; set it with `-nodes.testInstanceUsesCloud YES`.
public struct TestInstanceUsesCloudSetting: SettingsKey {
	public static let defaultValue = false
	public static var name: String { "nodes.testInstanceUsesCloud" }
}

/// "Allow my other Macs to control sessions here": a node following one of this Mac's hosted sessions may send it
/// prompts, answer its permission requests (allow once or deny) and interrupt it, which runs tools on this Mac; and a
/// node following a session another app has open here may send a prompt that first continues it in QuadNode (when
/// Continue in QuadNode could). Only while sharing is on; off until the user turns it on.
public struct AllowControlFromOtherMacsSetting: SettingsKey {
	public static let defaultValue = false
}

public extension NodeLink {
	/// Starts or stops the link to match `ShareWithOtherMacsSetting` (at launch, and when the toggle changes), and
	/// applies the control and colour settings with it.
	func applySharingSetting() {
		applyControlSetting()
		applyColorSetting()
		if ShareWithOtherMacsSetting.sharedValue {
			start()
		} else {
			Task { await stop() }
		}
	}

	/// Lets other nodes control this node's hosted sessions while both settings are on.
	func applyControlSetting() {
		let allows = ShareWithOtherMacsSetting.sharedValue && AllowControlFromOtherMacsSetting.sharedValue
		if allowsRemoteControl != allows { allowsRemoteControl = allows }
	}
}

extension NodeLinkState {
	/// One line for Settings.
	var statusText: String {
		switch self {
		case .off: "Off"
		case .starting: "Starting…"
		case .on(let count) where count == 0: "On, no other Macs connected"
		case .on(let count): count == 1 ? "On, 1 Mac connected" : "On, \(count) Macs connected"
		case .unavailable(let reason): reason
		}
	}
}

extension NodeCloudState {
	/// One line for Settings.
	var statusText: String {
		switch self {
		case .off: "Off"
		case .starting: "Starting…"
		case .on: "On"
		case .unavailable(let reason): reason
		}
	}

	var isUnavailable: Bool {
		if case .unavailable = self { true } else { false }
	}
}
