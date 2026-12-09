import Foundation

/// `organizer.json`: `{"version":1,"sessions":{"<session id>":{"tags":[…],"isDone":…,"isPinned":…,"isHidden":…,"doneAt":"<ISO-8601>","transcriptMode":"compact","movedIn":{…}}}}`.
extension SessionMetadataStore {
	struct File: Codable {
		/// The format this build writes. A file from an older format is backed up before it's rewritten.
		static let currentVersion = 1
		/// The format the file was written in; a file without one is version 1.
		var version = currentVersion
		var sessions: [String: SessionMetadata]

		init(sessions: [String: SessionMetadata]) {
			self.sessions = sessions
		}

		init(from decoder: any Decoder) throws {
			let container = try decoder.container(keyedBy: CodingKeys.self)
			version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
			sessions = try container.decode([String: SessionMetadata].self, forKey: .sessions)
		}
	}

	/// Reads the file if it hasn't been read yet, off the main actor. Changes made before it are kept (and saved).
	public func load() async {
		guard let fileURL, !isLoaded else { return }
		finishLoading(await BlockingIO.run { Self.read(fileURL) })
	}

	/// Takes the file's entries, with any changes made before loading on top. An unreadable file is moved aside.
	func finishLoading(_ result: Result<File?, any Error>) {
		guard !isLoaded, let fileURL else { return }
		isLoaded = true
		switch result {
		case .success(let file):
			let changed = !entries.isEmpty
			fileVersion = file?.version
			entries = (file?.sessions ?? [:]).merging(entries) { _, mine in mine }
			if changed { save() }
		case .failure(let error):
			try? FileManager.default.moveItem(at: fileURL, to: fileURL.appendingPathExtension("unreadable"))
			lastError = "Couldn't read \(fileURL.lastPathComponent): \(error.localizedDescription)"
			if !entries.isEmpty { save() }
		}
	}

	/// nil for a missing file (an empty store).
	nonisolated static func read(_ url: URL) -> Result<File?, any Error> {
		Result {
			guard FileManager.default.fileExists(atPath: url.path) else { return nil }
			let decoder = JSONDecoder()
			decoder.dateDecodingStrategy = .iso8601
			return try decoder.decode(File.self, from: Data(contentsOf: url))
		}
	}

	/// Writes the whole file atomically (temp file + rename), creating the directory if needed; not before it's loaded.
	/// The first save over a file from an older format backs it up first, and leaves the file alone if that fails.
	func save() {
		guard let fileURL, isLoaded, backUpOlderFormat(fileURL) else { return }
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
