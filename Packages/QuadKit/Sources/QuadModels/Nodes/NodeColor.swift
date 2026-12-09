import Foundation

/// The colour a node picked for itself (`NodeInfo.color`), by name from a small fixed palette of system colours; other
/// nodes show its sessions with a label in it.
public enum NodeColor: String, Codable, Sendable, Hashable, CaseIterable, Identifiable {
	case red, orange, yellow, green, mint, teal, cyan, blue, indigo, purple, pink, brown

	public var id: String { rawValue }

	/// The name capitalised, for menus.
	public var displayName: String { rawValue.capitalized }
}
