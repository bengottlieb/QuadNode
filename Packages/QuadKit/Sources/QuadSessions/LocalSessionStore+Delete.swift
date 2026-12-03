import Foundation

#if os(macOS)
	extension LocalSessionStore {
		/// Moves `projects/<folder>/<id>.jsonl` to the Trash, then its sibling `projects/<folder>/<id>/` (subagent
		/// transcripts, tool results) if there is one. Nothing is unlinked and nothing else is touched: not other transcripts,
		/// not the project folder (even if left empty), not `sessions/` or the desktop app's records. Refuses when the file
		/// isn't a regular file directly inside a project folder, or while a live process record names the session.
		public func delete(_ session: SessionSummary) async throws {
			guard session.provider == .claude, let fileURL = session.fileURL else { throw SessionStoreError.notImplemented }
			try checkTranscript(fileURL, sessionID: session.id)
			if try await liveSessions().contains(where: { $0.sessionId == session.id }) { throw SessionStoreError.sessionInUse }
			let sibling = fileURL.deletingPathExtension()
			let trash = trash
			try await BlockingIO.run {
				Result {
					try trash(fileURL)
					if Self.itemType(sibling) == .typeDirectory { try trash(sibling) }
				}
			}.get()
		}

		/// The transcript must be a regular file (not a link) named `<session id>.jsonl` (an id not starting with a dot, so the
		/// sibling folder is never `.` or `..`), in a folder whose parent is the projects directory (links above it resolved).
		func checkTranscript(_ url: URL, sessionID: String) throws {
			let folder = url.deletingLastPathComponent().resolvingSymlinksInPath()
			let isInProjects = folder.deletingLastPathComponent().path == projectsDirectory.resolvingSymlinksInPath().path
			let isNamed = !sessionID.isEmpty && !sessionID.hasPrefix(".") && url.lastPathComponent == sessionID + ".jsonl"
			guard isInProjects, isNamed, Self.itemType(url) == .typeRegular else {
				throw SessionStoreError.notATranscript(url)
			}
		}

		/// The item's own type, without following a symbolic link; nil if it doesn't exist.
		static func itemType(_ url: URL) -> FileAttributeType? {
			let attributes = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
			return attributes?[.type] as? FileAttributeType
		}
	}
#endif
