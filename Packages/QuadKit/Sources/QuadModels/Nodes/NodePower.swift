import Foundation

/// A node's power as it publishes it in its `NodeSnapshot`: what it runs on, whether sharing keeps it from idle-sleeping,
/// and since when it has been asleep (published as it goes to sleep, cleared when it wakes).
public struct NodePower: Codable, Sendable, Hashable {
	/// `source` values this version writes; any other value is kept as it came.
	public static let ac = "ac"
	public static let battery = "battery"

	/// "ac", "battery", or a value a newer version writes.
	public var source: String
	/// The node holds an idle-system-sleep assertion while sharing (on AC power only).
	public var isKeptAwake: Bool
	/// When the node went to sleep; nil while it's awake.
	public var asleepSince: Date?

	public init(source: String, isKeptAwake: Bool, asleepSince: Date? = nil) {
		self.source = source
		self.isKeptAwake = isKeptAwake
		self.asleepSince = asleepSince
	}

	public var isOnBattery: Bool { source == Self.battery }

	private enum CodingKeys: String, CodingKey {
		case source, isKeptAwake, asleepSince
	}

	/// Tolerant: every field is optional, and a value of the wrong type reads as missing.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		source = (try? container.decode(String.self, forKey: .source)) ?? ""
		isKeptAwake = (try? container.decode(Bool.self, forKey: .isKeptAwake)) ?? false
		asleepSince = try? container.decode(Date.self, forKey: .asleepSince)
	}
}
