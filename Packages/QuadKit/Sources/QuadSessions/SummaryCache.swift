import Foundation

#if os(macOS)
	/// Summaries of transcripts already scanned, reused while a file's size and modification date are unchanged,
	/// so refreshing the list after a change only rescans the files that changed.
	actor SummaryCache {
		struct Stamp: Hashable, Sendable {
			let size: Int
			let modified: Date
		}

		private var summaries: [URL: (stamp: Stamp, summary: SessionSummary)] = [:]

		func summary(for url: URL, stamp: Stamp) -> SessionSummary? {
			guard let cached = summaries[url], cached.stamp == stamp else { return nil }
			return cached.summary
		}

		/// Replaces the cache with the latest listing (dropping files that no longer exist).
		func replace(with listing: [URL: (stamp: Stamp, summary: SessionSummary)]) {
			summaries = listing
		}
	}
#endif
