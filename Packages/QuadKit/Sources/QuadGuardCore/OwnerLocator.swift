import Foundation

/// Finds the CLI process a hook runs for. The CLI runs hooks as its own children and sets
/// `CLAUDE_PID` to its pid (verified on 2.1.332); that pid is trusted only if it really is an
/// ancestor. Otherwise the parent chain is walked to the first process whose
/// `~/.claude/sessions/<pid>.json` names this session (the `*.key` files there are never opened).
public struct OwnerLocator: Sendable {
	public let sessionsDirectory: URL
	/// pid → parent pid; injectable for tests.
	let parentOf: @Sendable (Int32) -> Int32?

	public init(sessionsDirectory: URL, parentOf: @escaping @Sendable (Int32) -> Int32? = OwnerLocator.parentPID) {
		self.sessionsDirectory = sessionsDirectory
		self.parentOf = parentOf
	}

	public static var standardSessionsDirectory: URL {
		FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/sessions", directoryHint: .isDirectory)
	}

	/// The owning CLI's pid, or nil if it can't be established.
	public func owner(sessionId: String, environment: [String: String], start: Int32 = getppid()) -> Int32? {
		let chain = ancestors(from: start)
		if let claimed = environment["CLAUDE_PID"].flatMap(Int32.init), chain.contains(claimed) { return claimed }
		return chain.first { registeredSession(of: $0) == sessionId }
	}

	/// `start` and its ancestors, nearest first, up to 16 and stopping before launchd.
	func ancestors(from start: Int32) -> [Int32] {
		var chain: [Int32] = []
		var pid = start
		while pid > 1, chain.count < 16, !chain.contains(pid) {
			chain.append(pid)
			guard let parent = parentOf(pid) else { break }
			pid = parent
		}
		return chain
	}

	private func registeredSession(of pid: Int32) -> String? {
		guard let data = try? Data(contentsOf: sessionsDirectory.appending(path: "\(pid).json")) else { return nil }
		return ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["sessionId"] as? String
	}

	public static let parentPID: @Sendable (Int32) -> Int32? = { pid in
		var info = kinfo_proc()
		var size = MemoryLayout<kinfo_proc>.stride
		var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
		guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
		return info.kp_eproc.e_ppid
	}
}
