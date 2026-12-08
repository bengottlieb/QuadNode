import Foundation

/// Whether a session another app has open on its node can be continued in QuadNode there for a prompt from another
/// node (`SessionLiveState.takeOver`, docs/protocol.md §7): available, or blocked and why (the owner's own wording).
public enum SessionTakeOver: Sendable, Hashable {
	case available
	case blocked(reason: String)
}

extension SessionTakeOver: Codable {
	private enum CodingKeys: String, CodingKey {
		case status, reason
	}

	/// A status this version doesn't know throws, so the live state reads it as nil (not applicable); a blocked one
	/// without a reason has an empty one.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		switch try container.decode(String.self, forKey: .status) {
		case "available": self = .available
		case "blocked": self = .blocked(reason: (try? container.decode(String.self, forKey: .reason)) ?? "")
		case let status: throw DecodingError.dataCorruptedError(forKey: .status, in: container, debugDescription: "Unknown takeover status \(status)")
		}
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		switch self {
		case .available:
			try container.encode("available", forKey: .status)
		case .blocked(let reason):
			try container.encode("blocked", forKey: .status)
			try container.encode(reason, forKey: .reason)
		}
	}
}
