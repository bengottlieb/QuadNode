import Foundation

/// `organizer.json`: `{"version":1,"sessions":{"<session id>":{"tags":[…],"isDone":…,"isPinned":…,"isHidden":…,"doneAt":"<ISO-8601>","transcriptMode":"compact","movedIn":{…}}}}`.
extension SessionMetadataStore {
	struct File: Codable {
		var version = 1
		var sessions: [String: SessionMetadata]
	}

	/// Reads the file if it hasn't been read yet, off the main actor. Changes made before it are kept (and saved).
	public func load() async {
		guard let fileURL, !isLoaded else { return }
		finishLoading(await BlockingIO.run { Self.read(fileURL) })
	}

	/// Takes the file's entries, with any changes made before loading on top. An unreadable file is moved aside.
	func finishLoading(_ result: Result<[String: SessionMetadata], any Error>) {
		guard !isLoaded, let fileURL else { return }
		isLoaded = true
		switch result {
		case .success(let loaded):
			let changed = !entries.isEmpty
			entries = loaded.merging(entries) { _, mine in mine }
			if changed { save() }
		case .failure(let error):
			try? FileManager.default.moveItem(at: fileURL, to: fileURL.appendingPathExtension("unreadable"))
			lastError = "Couldn't read \(fileURL.lastPathComponent): \(error.localizedDescription)"
			if !entries.isEmpty { save() }
		}
	}

	/// A missing file is an empty store.
	nonisolated static func read(_ url: URL) -> Result<[String: SessionMetadata], any Error> {
		Result {
			guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
			let decoder = JSONDecoder()
			decoder.dateDecodingStrategy = .iso8601
			return try decoder.decode(File.self, from: Data(contentsOf: url)).sessions
		}
	}

	/// Writes the whole file atomically (temp file + rename), creating the directory if needed; not before it's loaded.
	func save() {
		guard let fileURL, isLoaded else { return }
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
