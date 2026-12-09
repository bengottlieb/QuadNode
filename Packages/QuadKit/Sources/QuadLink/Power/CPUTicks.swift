import Foundation

/// Cumulative CPU ticks summed over every core, as `host_processor_info` counts them: busy (user, system, nice) and idle.
public struct CPUTicks: Sendable, Hashable {
	public var busy: UInt64
	public var idle: UInt64

	public init(busy: UInt64, idle: UInt64) {
		self.busy = busy
		self.idle = idle
	}

	/// Whole-system CPU use between `earlier` and this reading, 0–100 (as Activity Monitor shows it); nil when no tick
	/// passed or a counter went backwards (it wrapped).
	public func percent(since earlier: CPUTicks) -> Double? {
		guard busy >= earlier.busy, idle >= earlier.idle else { return nil }
		let busyDelta = busy - earlier.busy
		let total = busyDelta + (idle - earlier.idle)
		guard total > 0 else { return nil }
		return Double(busyDelta) / Double(total) * 100
	}
}
