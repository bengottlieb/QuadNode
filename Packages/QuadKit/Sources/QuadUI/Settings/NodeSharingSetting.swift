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

public extension NodeLink {
	/// Starts or stops the link to match `ShareWithOtherMacsSetting` (at launch, and when the toggle changes).
	func applySharingSetting() {
		if ShareWithOtherMacsSetting.sharedValue {
			start()
		} else {
			Task { await stop() }
		}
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
