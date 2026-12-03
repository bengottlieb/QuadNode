import Foundation
import QuadModels

#if os(macOS)
	/// Reads `~/.claude/projects/*/*.jsonl` and `~/.claude/sessions/*.json` (and the desktop app's session files for
	/// their `local_…` ids). Never writes to any of them, and never opens the `sessions/*.key` secrets.
	public struct LocalSessionStore: SessionStore {
		public let claudeDirectory: URL
		public let desktopSessionsDirectory: URL?
		let cache = SummaryCache()
		let monitor: SessionStatusMonitor
		/// Moves an item to the Trash (`delete(_:)`); tests move it to a temporary folder instead.
		var trash: @Sendable (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }

		public init(claudeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude"), desktopSessionsDirectory: URL? = nil) {
			self.claudeDirectory = claudeDirectory
			self.desktopSessionsDirectory = desktopSessionsDirectory
			monitor = SessionStatusMonitor(sessionsDirectory: claudeDirectory.appending(path: "sessions"))
		}

		public var projectsDirectory: URL { claudeDirectory.appending(path: "projects") }
		public var liveSessionsDirectory: URL { claudeDirectory.appending(path: "sessions") }

		/// Newest first, with `owner` set for sessions a running CLI process owns. Only the head and tail
		/// of each transcript are read, and unchanged files are served from a cache.
		public func sessions() async throws -> [SessionSummary] {
			async let summaries = scanSummaries()
			let records = try await liveSessions()
			let owners = LiveSessionReader.owners(records)
			var desktopIds: [String: Set<String>] = [:]
			for record in records {
				if let host = record.hostSessionId, DesktopAppLink.isLocalId(host) {
					desktopIds[record.sessionId, default: []].insert(host)
				}
			}
			return await summaries
				.map { summary in
					var summary = summary
					summary.owner = owners[summary.id]
					summary.desktopHostSessionIds = desktopIds[summary.id] ?? []
					return summary
				}
				.sorted { $0.modified > $1.modified }
		}

		public func entries(for session: SessionSummary) async throws -> [TranscriptEntry] {
			guard let fileURL = session.fileURL else { throw SessionStoreError.notImplemented }
			return try await Self.readEntries(fileURL)
		}

		public func tail(_ session: SessionSummary) -> AsyncThrowingStream<TranscriptEntry, any Error> {
			guard let fileURL = session.fileURL else { return AsyncThrowingStream { $0.finish() } }
			return TranscriptTail.stream(fileURL)
		}

		public func liveSessions() async throws -> [LiveSessionRecord] {
			LiveSessionReader.records(in: liveSessionsDirectory)
		}

		public func processStatuses(for sessions: [SessionSummary]) async -> [String: SessionProcessStatus] {
			await monitor.statuses(for: sessions)
		}

		public func desktopSessions() async -> DesktopAppLink.Index {
			await Self.readDesktopIndex(desktopSessionsDirectory)
		}

		@concurrent static func readDesktopIndex(_ directory: URL?) async -> DesktopAppLink.Index {
			if let directory { return DesktopAppLink.index(directory: directory) }
			return DesktopAppLink.index(applicationSupport: .applicationSupportDirectory, runningProfiles: DesktopAppInstances.runningProfileDirectories())
		}

		/// Fires when a top-level transcript or a live-session record is added, changed or removed.
		public func changes() -> AsyncStream<Void> {
			DirectoryWatcher.changes(in: [projectsDirectory, liveSessionsDirectory]) { path in
				let url = URL(filePath: path)
				let parent = url.deletingLastPathComponent().lastPathComponent
				if url.pathExtension == "json" { return parent == "sessions" }
				return url.pathExtension == "jsonl" && !path.contains("/subagents/")
			}
		}

		@concurrent static func readEntries(_ url: URL) async throws -> [TranscriptEntry] {
			guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { throw SessionStoreError.unreadable(url) }
			return JSONLines.lines(in: data).compactMap { try? JSONLines.decode(TranscriptEntry.self, from: $0) }
		}
	}
#endif
