import Foundation

/// Whether this node is sharing with the user's other nodes.
public enum NodeLinkState: Sendable, Hashable {
	/// Sharing is off.
	case off
	/// Looking up the key or opening the network service.
	case starting
	/// Publishing and listening; `connectedNodes` other nodes are connected right now.
	case on(connectedNodes: Int)
	/// Sharing is on but can't run, for a reason to show the user (no iCloud account, no network service, …).
	case unavailable(reason: String)

	public var isOn: Bool {
		if case .on = self { true } else { false }
	}
}
