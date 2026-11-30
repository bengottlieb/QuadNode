import Foundation
import Darwin

extension GuardStore {
	/// Whether the CLI process `pid` has the guard loaded for `sessionId`: it wrote a record for the session (any hook
	/// does) since it started. Hooks load at process start, so a process started before the guard was installed never
	/// writes one. A record older than `processStart` belongs to an earlier process that had the same pid.
	public func isGuarding(sessionId: String, pid: Int32, processStart: Date?) -> Bool {
		guard let record = load(sessionId: sessionId, pid: pid) else { return false }
		guard let processStart else { return true }
		return record.updatedAt >= processStart.addingTimeInterval(-1)
	}

	/// The running process's start time (libproc), nil if it isn't running or can't be read.
	public static func processStart(_ pid: Int32) -> Date? {
		var info = proc_bsdinfo()
		let size = Int32(MemoryLayout<proc_bsdinfo>.size)
		guard pid > 0, proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
		return Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1_000_000)
	}
}
