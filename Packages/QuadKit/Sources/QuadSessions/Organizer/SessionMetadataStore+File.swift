import Foundation

/// `organizer.json`: `{"version":1,"sessions":{"<session id>":{"tags":[…],"isDone":…,"isPinned":…,"doneAt":"<ISO-8601>"}}}`.
extension SessionMetadataStore {
	struct File: Codable {
		var version = 1
		var sessions: [String: SessionMetadata]
	}

	/// A missing file is an empty store.
	static func load(_ url: URL) throws -> [String: SessionMetadata] {
		guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .iso8601
		return try decoder.decode(File.self, from: Data(contentsOf: url)).sessions
	}

	/// Writes the whole file atomically (temp file + rename), creating the directory if needed.
	func save() {
		guard let fileURL else { return }
		let encoder = JSONEncoder()
		encoder.dateEncodingStrategy = .iso8601
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
		do {
			try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
			try encoder.encode(File(sessions: entries)).write(to: fileURL, options: .atomic)
			lastError = nil
		} catch {
			lastError = "Couldn't save \(fileURL.lastPathComponent): \(error.localizedDescription)"
		}
	}
}
