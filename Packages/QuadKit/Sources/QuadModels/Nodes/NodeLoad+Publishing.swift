import Foundation

/// The bucketing rule that keeps a node's published load from changing on every sample (a snapshot republishes on any
/// change). CPU is published in steps of 10 %, memory in whole GB (GiB, as macOS shows it). A published figure only
/// moves once the raw reading is at least a full step away from it, then snaps to the nearest step: a Mac hovering
/// around a step boundary (34–36 %) keeps its figure instead of flapping between two buckets.
public extension NodeLoad {
	static let cpuStep = 10
	static let memoryStep: Int64 = 1 << 30

	/// The load to publish after a raw sample, given what was published before (nil: nothing yet, so snap the raw values).
	static func published(after previous: NodeLoad?, cpuPercent: Double, availableMemoryBytes: Int64, totalMemoryBytes: Int64) -> NodeLoad {
		let cpu = min(max(cpuPercent, 0), 100)
		let total = snapped(Double(totalMemoryBytes), step: Double(memoryStep))
		let available = Double(min(max(availableMemoryBytes, 0), max(totalMemoryBytes, 0)))
		let newCPU = previous.map { moved(from: Double($0.cpuPercent), to: cpu, step: Double(cpuStep)) } ?? snapped(cpu, step: Double(cpuStep))
		let newAvailable = previous.map { moved(from: Double($0.availableMemoryBytes), to: available, step: Double(memoryStep)) } ?? snapped(available, step: Double(memoryStep))
		return NodeLoad(cpuPercent: Int(newCPU), availableMemoryBytes: Int64(min(newAvailable, total)), totalMemoryBytes: Int64(total))
	}

	private static func snapped(_ value: Double, step: Double) -> Double {
		(value / step).rounded() * step
	}

	/// `published` unless `raw` is at least a step away from it, else `raw` snapped to the nearest step.
	private static func moved(from published: Double, to raw: Double, step: Double) -> Double {
		abs(raw - published) >= step ? snapped(raw, step: step) : published
	}
}
