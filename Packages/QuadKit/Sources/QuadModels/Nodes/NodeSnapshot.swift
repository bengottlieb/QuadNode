import Foundation

/// Everything one node publishes at a moment: the node, its projects, and its sessions with their status.
/// Every transport encodes it with `encoded()` and reads it with `decode(_:)`, so all of them carry the same bytes.
public struct NodeSnapshot: Sendable, Hashable {
	/// The format version: 2 since node ids are derived from the Mac's hardware and user (`NodeIdentityStore.thisMac()`);
	/// 1 was a random id minted per installation. A snapshot without a version is version 1.
	public static let currentVersion = 2
	/// Receivers ignore older snapshots: a version-1 node is the same Mac under an old id and would be listed twice.
	public static let minimumAcceptedVersion = 2

	public var version: Int
	public var node: NodeInfo
	public var generatedAt: Date
	public var projects: [NodeProject]
	public var sessions: [NodeSession]
	/// The node's power; nil from a node that doesn't publish it (older versions, or iOS).
	public var power: NodePower?
	/// The node's CPU and memory load, bucketed (`NodeLoad+Publishing`); nil from a node that doesn't publish it (older
	/// versions, or iOS).
	public var load: NodeLoad?

	public init(version: Int = NodeSnapshot.currentVersion, node: NodeInfo, generatedAt: Date, projects: [NodeProject], sessions: [NodeSession], power: NodePower? = nil, load: NodeLoad? = nil) {
		self.version = version
		self.node = node
		self.generatedAt = generatedAt
		self.projects = projects
		self.sessions = sessions
		self.power = power
		self.load = load
	}

	/// Whether receivers keep it: its version is `minimumAcceptedVersion` or newer.
	public var isAccepted: Bool {
		version >= Self.minimumAcceptedVersion
	}

	/// Compact, sorted-key JSON with ISO-8601 dates (whole seconds): equal snapshots give equal bytes, so a transport can
	/// compare them to skip a redundant send.
	public func encoded() throws -> Data {
		try Self.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> NodeSnapshot {
		try decoder().decode(NodeSnapshot.self, from: data)
	}

	/// The shared configuration, also for encoding a part of a snapshot (one session, one project) on its own.
	public static func encoder() -> JSONEncoder {
		let encoder = JSONEncoder()
		encoder.dateEncodingStrategy = .iso8601
		encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
		return encoder
	}

	public static func decoder() -> JSONDecoder {
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .iso8601
		return decoder
	}
}

extension NodeSnapshot: Codable {
	private enum CodingKeys: String, CodingKey {
		case version, node, generatedAt, projects, sessions, power, load
	}

	/// Tolerant: `node` and `generatedAt` are required; a project or session that can't be decoded is skipped rather
	/// than failing the whole snapshot, and a power state or load that can't be decoded reads as nil.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		version = (try? container.decode(Int.self, forKey: .version)) ?? 1
		node = try container.decode(NodeInfo.self, forKey: .node)
		generatedAt = try container.decode(Date.self, forKey: .generatedAt)
		projects = ((try? container.decode([Lossy<NodeProject>].self, forKey: .projects)) ?? []).compactMap(\.value)
		sessions = ((try? container.decode([Lossy<NodeSession>].self, forKey: .sessions)) ?? []).compactMap(\.value)
		power = try? container.decodeIfPresent(NodePower.self, forKey: .power)
		load = try? container.decodeIfPresent(NodeLoad.self, forKey: .load)
	}
}

/// One array element that decodes as nil instead of failing the array.
struct Lossy<Value: Decodable>: Decodable {
	let value: Value?

	init(from decoder: Decoder) throws {
		value = try? Value(from: decoder)
	}
}
