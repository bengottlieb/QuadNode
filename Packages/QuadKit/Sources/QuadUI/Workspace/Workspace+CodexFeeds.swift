import Foundation
import QuadModels
import QuadSessions

/// Codex sessions followed by other Macs (docs/protocol.md §6): served from feed files the app server's history is
/// copied into (`CodexFeeds`), since the CLI keeps no transcript QuadNode reads.
extension Workspace {
	#if os(macOS)
		/// Keeps Codex feed files in `<node folder>/CodexFeeds` (the app, at launch); deletes ones untouched for 30 days.
		public func enableCodexFeeds(nodeDirectory: URL) {
			guard let codexHistory else { return }
			let directory = nodeDirectory.appending(path: "CodexFeeds", directoryHint: .isDirectory)
			codexFeeds = CodexFeeds(directory: directory, history: codexHistory)
			Task { await BlockingIO.run { CodexFeeds.prune(directory: directory) } }
		}
	#endif

	/// The session's feed file, refreshed for this follow marker; nil without feeds (iOS, or not turned on).
	func codexFeed(for session: SessionSummary) -> URL? {
		#if os(macOS)
			codexFeeds?.feed(for: session.rawID)
		#else
			nil
		#endif
	}
}
