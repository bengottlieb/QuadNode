import Foundation

/// A node's load as it publishes it in its `NodeSnapshot`: whole-system CPU use and the memory available to apps, already
/// bucketed (`NodeLoad.published(after:cpuPercent:availableMemoryBytes:totalMemoryBytes:)`) so an idle Mac's snapshot
/// stays unchanged between samples.
public struct NodeLoad: Codable, Sendable, Hashable {
	/// CPU use across all cores, 0–100, a multiple of `cpuStep`.
	public var cpuPercent: Int
	/// Free plus reclaimable (inactive, purgeable) memory, a multiple of `memoryStep`.
	public var availableMemoryBytes: Int64
	/// Physical memory, a multiple of `memoryStep`.
	public var totalMemoryBytes: Int64

	public init(cpuPercent: Int, availableMemoryBytes: Int64, totalMemoryBytes: Int64) {
		self.cpuPercent = cpuPercent
		self.availableMemoryBytes = availableMemoryBytes
		self.totalMemoryBytes = totalMemoryBytes
	}

	private enum CodingKeys: String, CodingKey {
		case cpuPercent, availableMemoryBytes, totalMemoryBytes
	}

	/// Tolerant: every field is optional, and a value of the wrong type reads as 0.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		cpuPercent = (try? container.decode(Int.self, forKey: .cpuPercent)) ?? 0
		availableMemoryBytes = (try? container.decode(Int64.self, forKey: .availableMemoryBytes)) ?? 0
		totalMemoryBytes = (try? container.decode(Int64.self, forKey: .totalMemoryBytes)) ?? 0
	}
}
