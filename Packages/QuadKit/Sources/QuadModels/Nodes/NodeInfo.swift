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
	/// The colour the user picked for this Mac; nil for none (and for a name this version doesn't know).
	public var color: NodeColor?
	/// An iPhone or iPad running the remote client: it follows and controls Macs' sessions but has none of its own.
	/// It publishes a snapshot so Macs can reach it, but isn't listed as a Mac (`RemoteNode.isListed`). Sent only when
	/// true; older builds ignore it.
	public var isRemoteClient = false
	/// Set only on a test instance (a DEBUG build started with `QUADNODE_NODE_DIRECTORY`): the hardware-derived node id of
	/// the Mac it runs on, "" when that can't be read. Only instances on that Mac list it (`accepts(_:)`). Sent only when
	/// set; older builds ignore it.
	public var testHostNodeID: String?

	public init(id: String, name: String, appVersion: String, color: NodeColor? = nil, isRemoteClient: Bool = false, testHostNodeID: String? = nil) {
		self.id = id
		self.name = name
		self.appVersion = appVersion
		self.color = color
		self.isRemoteClient = isRemoteClient
		self.testHostNodeID = testHostNodeID
	}

	private enum CodingKeys: String, CodingKey {
		case id, name, appVersion, color
		case isRemoteClient = "remoteClient"
		case testHostNodeID = "testHost"
	}

	/// Tolerant: only `id` is required.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		id = try container.decode(String.self, forKey: .id)
		name = (try? container.decode(String.self, forKey: .name)) ?? ""
		appVersion = (try? container.decode(String.self, forKey: .appVersion)) ?? ""
		color = (try? container.decode(String.self, forKey: .color)).flatMap(NodeColor.init(rawValue:))
		isRemoteClient = (try? container.decode(Bool.self, forKey: .isRemoteClient)) ?? false
		testHostNodeID = try? container.decode(String.self, forKey: .testHostNodeID)
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(id, forKey: .id)
		try container.encode(name, forKey: .name)
		try container.encode(appVersion, forKey: .appVersion)
		try container.encodeIfPresent(color, forKey: .color)
		if isRemoteClient { try container.encode(true, forKey: .isRemoteClient) }
		try container.encodeIfPresent(testHostNodeID, forKey: .testHostNodeID)
	}
}
