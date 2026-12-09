import Foundation
import QuadModels

#if os(macOS)
	/// The feed files (`CodexFeedFile`) of Codex sessions other nodes follow, in `<node folder>/CodexFeeds/<rawID>.jsonl`
	/// (docs/protocol.md §6), never under `~/.codex`. Each follow marker asks for the file (`feed(for:)`), which also
	/// refreshes it from the app server: no timer, the follower's heartbeat sets the pace. A session's refreshes never
	/// overlap and start at most every `minimumInterval`.
	@MainActor public final class CodexFeeds {
		/// Feed files untouched this long are deleted (`prune`), as followers' mirrors are.
		public nonisolated static let retention: TimeInterval = 30 * 24 * 60 * 60
		static let minimumInterval = Duration.seconds(5)

		public let directory: URL
		private let history: any CodexHistoryReading
		/// Each session's file once a refresh has opened it; absent while a refresh holds it.
		private var files: [String: CodexFeedFile] = [:]
		/// The running refresh of each session.
		var refreshes: [String: Task<Void, Never>] = [:]
		private var lastStarted: [String: ContinuousClock.Instant] = [:]

		public init(directory: URL, history: any CodexHistoryReading) {
			self.directory = directory
			self.history = history
		}

		/// The session's feed file, created if missing, with a refresh started; nil when it can't be created.
		public func feed(for rawID: String) -> URL? {
			guard !rawID.isEmpty, !rawID.hasPrefix("."), !rawID.contains("/") else { return nil }
			let url = directory.appending(path: rawID + ".jsonl")
			let manager = FileManager.default
			if !manager.fileExists(atPath: url.path) {
				guard (try? manager.createDirectory(at: directory, withIntermediateDirectories: true)) != nil,
					manager.createFile(atPath: url.path, contents: nil) else { return nil }
			}
			refresh(rawID, url: url)
			return url
		}

		private func refresh(_ rawID: String, url: URL) {
			let now = ContinuousClock.now
			guard refreshes[rawID] == nil, lastStarted[rawID].map({ now - $0 >= Self.minimumInterval }) ?? true else { return }
			lastStarted[rawID] = now
			let file = files.removeValue(forKey: rawID)
			let history = history
			refreshes[rawID] = Task {
				defer { refreshes[rawID] = nil }
				let entries = try? await history.entries(for: rawID)
				let updated = await BlockingIO.run { () -> CodexFeedFile? in
					guard var file = file ?? (try? CodexFeedFile(url: url)) else { return nil }
					if let entries { _ = try? file.append(entries) }
					return file
				}
				files[rawID] = updated
			}
		}

		/// Deletes feed files not modified within `retention`. Blocks: call through `BlockingIO`.
		public nonisolated static func prune(directory: URL, now: Date = .now) {
			let manager = FileManager.default
			let files = (try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
			for file in files where file.pathExtension == "jsonl" {
				let touched = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
				if now.timeIntervalSince(touched) > retention { try? manager.removeItem(at: file) }
			}
		}
	}
#endif
