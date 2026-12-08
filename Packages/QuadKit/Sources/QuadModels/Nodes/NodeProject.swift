import Foundation

/// A project one node has sessions in.
public struct NodeProject: Codable, Sendable, Hashable, Identifiable {
	public var identity: ProjectIdentity
	public var displayName: String
	/// The local root path on that node, for display only (meaningless on another Mac).
	public var path: String
	/// Uncommitted changes or unpushed commits in any of the project's working copies on that node; nil when unknown
	/// (not read yet, not a git repository, or a node that doesn't publish it). Optional, so no snapshot version change.
	public var pendingChanges: PendingChanges?

	public init(identity: ProjectIdentity, displayName: String, path: String, pendingChanges: PendingChanges? = nil) {
		self.identity = identity
		self.displayName = displayName
		self.path = path
		self.pendingChanges = pendingChanges
	}

	/// `identity.id`, the key sessions refer to in `NodeSession.project`.
	public var id: String { identity.id }

	private enum CodingKeys: String, CodingKey {
		case identity, displayName, path, pendingChanges
	}

	/// Tolerant: only `identity` is required.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		identity = try container.decode(ProjectIdentity.self, forKey: .identity)
		displayName = (try? container.decode(String.self, forKey: .displayName)) ?? ""
		path = (try? container.decode(String.self, forKey: .path)) ?? ""
		pendingChanges = try? container.decodeIfPresent(PendingChanges.self, forKey: .pendingChanges)
	}
}
