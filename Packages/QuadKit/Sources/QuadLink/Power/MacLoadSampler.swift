import Foundation
import QuadModels

#if os(macOS)
	/// This Mac's load, sampled on `MacPowerMonitor`'s poll: CPU use from the tick deltas since the previous sample (so the
	/// first sample only records ticks), and available memory from `vm_statistics64`. Each sample goes through the
	/// bucketing rule (`NodeLoad.published(after:…)`) against the last published load.
	struct MacLoadSampler {
		private let host = mach_host_self()
		private var previousTicks: CPUTicks?
		private(set) var published: NodeLoad?

		/// The load to publish after this sample; nil until there are two tick readings, or when a reading fails.
		mutating func sample() -> NodeLoad? {
			guard let ticks = Self.ticks(host: host) else { return published }
			defer { previousTicks = ticks }
			guard let previousTicks, let cpu = ticks.percent(since: previousTicks), let available = Self.availableMemory(host: host) else { return published }
			published = NodeLoad.published(after: published, cpuPercent: cpu, availableMemoryBytes: available, totalMemoryBytes: Int64(ProcessInfo.processInfo.physicalMemory))
			return published
		}

		/// Every core's ticks summed: user + system + nice as busy, idle as idle.
		static func ticks(host: host_t) -> CPUTicks? {
			var cpuCount: natural_t = 0
			var info: processor_info_array_t?
			var infoCount: mach_msg_type_number_t = 0
			guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount) == KERN_SUCCESS, let info else { return nil }
			defer { vm_deallocate(task_self_trap(), vm_address_t(UInt(bitPattern: info)), vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)) }
			var ticks = CPUTicks(busy: 0, idle: 0)
			for cpu in 0..<Int(cpuCount) {
				let base = cpu * Int(CPU_STATE_MAX)
				func state(_ index: Int32) -> UInt64 { UInt64(UInt32(bitPattern: info[base + Int(index)])) }
				ticks.busy += state(CPU_STATE_USER) + state(CPU_STATE_SYSTEM) + state(CPU_STATE_NICE)
				ticks.idle += state(CPU_STATE_IDLE)
			}
			return ticks
		}

		/// Free + inactive + purgeable pages: what apps can have without swapping, close to Activity Monitor's figure.
		static func availableMemory(host: host_t) -> Int64? {
			var stats = vm_statistics64()
			var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
			let result = withUnsafeMutablePointer(to: &stats) { pointer in
				pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(host, HOST_VM_INFO64, $0, &count) }
			}
			guard result == KERN_SUCCESS else { return nil }
			let pages = Int64(stats.free_count) + Int64(stats.inactive_count) + Int64(stats.purgeable_count)
			return pages * Int64(getpagesize())
		}
	}
#endif
