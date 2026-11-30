import Foundation
import QuadModels

#if os(macOS)
	extension LocalSessionStore {
		struct TranscriptFile: Sendable {
			let url: URL
			let stamp: SummaryCache.Stamp
		}

		/// Top-level transcripts: `projects/*/*.jsonl` (subagent transcripts live one level deeper and are skipped).
		func transcriptFiles() -> [TranscriptFile] {
			let manager = FileManager.default
			let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
			let folders = (try? manager.contentsOfDirectory(at: projectsDirectory, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
			return folders.flatMap { folder -> [TranscriptFile] in
				let files = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
				return files.compactMap { url in
					guard url.pathExtension == "jsonl", let values = try? url.resourceValues(forKeys: Set(keys)), values.isDirectory != true else { return nil }
					return TranscriptFile(url: url, stamp: .init(size: values.fileSize ?? 0, modified: values.contentModificationDate ?? .distantPast))
				}
			}
		}

		/// Scans the files concurrently, reusing cached summaries for unchanged files.
		@concurrent func scanSummaries() async -> [SessionSummary] {
			let files = transcriptFiles()
			let cache = cache
			let scanned = await withTaskGroup(of: (TranscriptFile, SessionSummary?).self) { group in
				for file in files {
					group.addTask {
						if let cached = await cache.summary(for: file.url, stamp: file.stamp) { return (file, cached) }
						return (file, try? TranscriptScanner.summary(for: file.url, size: file.stamp.size, modified: file.stamp.modified))
					}
				}
				var results: [URL: (stamp: SummaryCache.Stamp, summary: SessionSummary)] = [:]
				for await (file, summary) in group {
					if let summary { results[file.url] = (file.stamp, summary) }
				}
				return results
			}
			await cache.replace(with: scanned)
			return scanned.values.map(\.summary)
		}
	}
#endif
