import Foundation

/// A project one node has sessions in.
public struct NodeProject: Codable, Sendable, Hashable, Identifiable {
	public var identity: ProjectIdentity
	public var displayName: String
	/// The local root path on that node, for display only (meaningless on another Mac).
	public var path: String

	public init(identity: ProjectIdentity, displayName: String, path: String) {
		self.identity = identity
		self.displayName = displayName
		self.path = path
	}

	/// `identity.id`, the key sessions refer to in `NodeSession.project`.
	public var id: String { identity.id }

	private enum CodingKeys: String, CodingKey {
		case identity, displayName, path
	}

	/// Tolerant: only `identity` is required.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		identity = try container.decode(ProjectIdentity.self, forKey: .identity)
		displayName = (try? container.decode(String.self, forKey: .displayName)) ?? ""
		path = (try? container.decode(String.self, forKey: .path)) ?? ""
	}
}
