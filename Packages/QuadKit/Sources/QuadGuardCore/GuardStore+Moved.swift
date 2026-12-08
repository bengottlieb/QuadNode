import Foundation

extension GuardStore {
	/// `<directory>/moved`: one `<sessionId>.json` per session moving or moved away from this node (`MovedMark`).
	public var movedDirectory: URL { directory.appending(path: "moved", directoryHint: .isDirectory) }

	/// The session's moved mark; nil when there is none, or it can't be read (the guard fails open).
	public func movedMark(sessionId: String) -> MovedMark? {
		guard let url = movedURL(sessionId: sessionId), let data = try? Data(contentsOf: url) else { return nil }
		return try? JSONDecoder().decode(MovedMark.self, from: data)
	}

	/// Every readable moved mark, by session id.
	public func movedMarks() -> [String: MovedMark] {
		let files = (try? FileManager.default.contentsOfDirectory(at: movedDirectory, includingPropertiesForKeys: nil)) ?? []
		return files.reduce(into: [:]) { marks, file in
			guard file.pathExtension == "json" else { return }
			let sessionId = file.deletingPathExtension().lastPathComponent
			if let mark = movedMark(sessionId: sessionId) { marks[sessionId] = mark }
		}
	}

	/// Writes the mark atomically (a temp file renamed into place), so the guard never reads half of one.
	public func writeMovedMark(_ mark: MovedMark, sessionId: String) throws {
		guard let url = movedURL(sessionId: sessionId) else { throw CocoaError(.fileWriteInvalidFileName) }
		try FileManager.default.createDirectory(at: movedDirectory, withIntermediateDirectories: true)
		try JSONEncoder().encode(mark).write(to: url, options: .atomic)
	}

	/// Removes the mark; no mark is not an error.
	public func clearMovedMark(sessionId: String) throws {
		guard let url = movedURL(sessionId: sessionId) else { return }
		do {
			try FileManager.default.removeItem(at: url)
		} catch CocoaError.fileNoSuchFile {
			return
		}
	}

	/// Nil for a session id that isn't a plain id (as `fileURL(sessionId:pid:)`).
	private func movedURL(sessionId: String) -> URL? {
		guard fileURL(sessionId: sessionId, pid: 0) != nil else { return nil }
		return movedDirectory.appending(path: "\(sessionId).json")
	}
}
