import Foundation

/// One Mac running QuadNode (a node), as it describes itself in its `NodeSnapshot`.
public struct NodeInfo: Codable, Sendable, Hashable, Identifiable {
	/// A UUID string, stable per Mac and macOS user: derived from the Mac's hardware identifier and the user id
	/// (`NodeIdentityStore.thisMac()`), so every QuadNode instance of one user on one Mac has it; one minted into a
	/// folder for an instance started with `QUADNODE_NODE_DIRECTORY`, or when the hardware identifier can't be read.
	public var id: String
	/// The Mac's user-visible name.
	public var name: String
	public var appVersion: String

	public init(id: String, name: String, appVersion: String) {
		self.id = id
		self.name = name
		self.appVersion = appVersion
	}

	private enum CodingKeys: String, CodingKey {
		case id, name, appVersion
	}

	/// Tolerant: only `id` is required.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		id = try container.decode(String.self, forKey: .id)
		name = (try? container.decode(String.self, forKey: .name)) ?? ""
		appVersion = (try? container.decode(String.self, forKey: .appVersion)) ?? ""
	}
}
