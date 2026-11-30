import Foundation

/// One small JSON file per session + owning CLI process: `<directory>/<sessionId>.<pid>.json`.
public struct GuardStore: Sendable {
	public let directory: URL
	/// Whether a pid is still running; injectable for tests.
	let isAlive: @Sendable (Int32) -> Bool

	public init(directory: URL, isAlive: @escaping @Sendable (Int32) -> Bool = GuardStore.processIsAlive) {
		self.directory = directory
		self.isAlive = isAlive
	}

	/// `~/Library/Application Support/QuadNode/guard`.
	public static var standardDirectory: URL {
		URL.applicationSupportDirectory.appending(path: "QuadNode/guard", directoryHint: .isDirectory)
	}

	public func load(sessionId: String, pid: Int32) -> GuardRecord? {
		guard let url = fileURL(sessionId: sessionId, pid: pid), let data = try? Data(contentsOf: url) else { return nil }
		let record = try? JSONDecoder().decode(GuardRecord.self, from: data)
		return record?.sessionId == sessionId && record?.pid == pid ? record : nil
	}

	/// Best effort: a failed save only means the next prompt finds no state (and allows).
	public func save(_ record: GuardRecord) {
		guard let url = fileURL(sessionId: record.sessionId, pid: record.pid), let data = try? JSONEncoder().encode(record) else { return }
		try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		try? data.write(to: url, options: .atomic)
	}

	/// Deletes the records of processes that have exited.
	public func removeDeadRecords() {
		guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)) else { return }
		for name in names where name.hasSuffix(".json") {
			let parts = name.dropLast(5).split(separator: ".")
			guard parts.count == 2, let pid = Int32(parts[1]), !isAlive(pid) else { continue }
			try? FileManager.default.removeItem(at: directory.appending(path: name))
		}
	}

	/// Nil for a session id that isn't a plain id (it becomes part of a file name).
	func fileURL(sessionId: String, pid: Int32) -> URL? {
		guard !sessionId.isEmpty, sessionId.utf8.count <= 128, sessionId.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
		return directory.appending(path: "\(sessionId).\(pid).json")
	}

	public static let processIsAlive: @Sendable (Int32) -> Bool = { pid in
		pid > 0 && (kill(pid, 0) == 0 || errno == EPERM)
	}
}
