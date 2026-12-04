import Foundation

/// One Mac running QuadNode (a node), as it describes itself in its `NodeSnapshot`.
public struct NodeInfo: Codable, Sendable, Hashable, Identifiable {
	/// Stable per installation: a UUID generated once and kept in QuadNode's Application Support folder.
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
