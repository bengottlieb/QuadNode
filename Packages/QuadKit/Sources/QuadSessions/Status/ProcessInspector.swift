import Foundation

#if os(macOS)
	import Darwin

	/// libproc reads of other processes (no entitlement needed for the user's own processes).
	enum ProcessInspector {
		/// Nanoseconds per mach tick: `proc_pid_rusage` reports CPU time in mach absolute time units.
		static let nanosPerTick: Double = {
			var info = mach_timebase_info_data_t()
			mach_timebase_info(&info)
			return Double(info.numer) / Double(info.denom)
		}()

		static func info(_ pid: Int32) -> proc_bsdinfo? {
			var info = proc_bsdinfo()
			let size = Int32(MemoryLayout<proc_bsdinfo>.size)
			return proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size ? info : nil
		}

		static func sample(_ pid: Int32) -> ProcessSample? {
			guard let info = info(pid) else { return nil }
			let name = withUnsafeBytes(of: info.pbi_name) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
			let comm = withUnsafeBytes(of: info.pbi_comm) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
			let start = Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1_000_000)
			return ProcessSample(pid: pid, parentPid: Int32(info.pbi_ppid), name: name.isEmpty ? comm : name, startedAt: start)
		}

		/// The process's argv (`KERN_PROCARGS2`, the user's own processes only); empty if it can't be read.
		static func arguments(_ pid: Int32) -> [String] {
			var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
			var size = 0
			guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 0 else { return [] }
			var buffer = [UInt8](repeating: 0, count: size)
			guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else { return [] }
			return ProcessArguments.parse(Array(buffer.prefix(size)))
		}

		static func children(of pid: Int32) -> [Int32] {
			var buffer = [Int32](repeating: 0, count: 64)
			while true {
				let count = Int(proc_listchildpids(pid, &buffer, Int32(buffer.count * MemoryLayout<Int32>.size)))
				guard count > 0 else { return [] }
				if count < buffer.count { return Array(buffer.prefix(count)) }
				buffer = [Int32](repeating: 0, count: buffer.count * 2)
			}
		}

		/// Every process below `root` (not `root` itself), at most `limit` of them. Only the shells directly under `root`
		/// carry their arguments: `ProcessTree` needs them to tell a helper from a tool command.
		static func descendants(of root: Int32, limit: Int = 200) -> [ProcessSample] {
			var result: [ProcessSample] = []
			var queue = children(of: root)
			var seen: Set<Int32> = [root]
			while !queue.isEmpty, result.count < limit {
				let pid = queue.removeFirst()
				guard seen.insert(pid).inserted, var sample = sample(pid) else { continue }
				if sample.parentPid == root, ProcessTree.shells.contains(sample.name) { sample.arguments = arguments(pid) }
				result.append(sample)
				queue += children(of: pid)
			}
			return result
		}

		/// User + system CPU time in seconds.
		static func cpuSeconds(_ pid: Int32) -> Double? {
			var usage = rusage_info_v2()
			let result = withUnsafeMutablePointer(to: &usage) { pointer in
				pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
			}
			guard result == 0 else { return nil }
			return Double(usage.ri_user_time + usage.ri_system_time) * nanosPerTick / 1_000_000_000
		}

		/// The pid is alive and is the process that wrote the record: it started no later than the record's `startedAt`
		/// (and not more than `maxLaunchDelay` earlier; the desktop app's processes register ~20 s after launch),
		/// so a recycled pid doesn't count.
		static func isProcess(_ pid: Int32, startedAround recordStart: Date?, maxLaunchDelay: TimeInterval = 300) -> Bool {
			guard LiveSessionReader.isRunning(pid) else { return false }
			guard let recordStart, let started = sample(pid)?.startedAt else { return true }
			let delay = recordStart.timeIntervalSince(started)
			return delay > -5 && delay < maxLaunchDelay
		}
	}
#endif
