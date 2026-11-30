import Foundation
import Testing
@testable import QuadModels

/// Decodes a sample of the real transcripts on this Mac, read-only. Skipped when fewer than 3 exist.
/// Files touched in the last two minutes are left out, since a live session may be mid-write.
struct RealTranscriptTests {
	static let sample: [URL] = {
		let manager = FileManager.default
		let projects = manager.homeDirectoryForCurrentUser.appending(path: ".claude/projects")
		let folders = (try? manager.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)) ?? []
		let files = folders.flatMap { folder in
			((try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).filter { $0.pathExtension == "jsonl" }
		}
		let cutoff = Date().addingTimeInterval(-120)
		let dated = files.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
		return dated.filter { $0.1 < cutoff }.sorted { $0.1 > $1.1 }.prefix(8).map(\.0)
	}()

	@Test(.enabled(if: sample.count >= 3, "needs at least 3 transcripts in ~/.claude/projects"))
	func decodesRealTranscriptsWithoutThrowing() throws {
		var total = 0
		for url in Self.sample {
			let entries = try JSONLines.lines(in: Data(contentsOf: url)).map { try JSONLines.decode(TranscriptEntry.self, from: $0) }
			for case .unknown(let unknown) in entries where ["user", "assistant", "system", "attachment"].contains(unknown.type) {
				Issue.record("\(url.lastPathComponent): \(unknown.type) entry fell back to unknown")
			}
			let conversation = Conversation(sessionId: url.deletingPathExtension().lastPathComponent, entries: entries)
			#expect(!conversation.items.isEmpty || entries.allSatisfy { $0.type != "assistant" })
			total += entries.count
		}
		#expect(total > 0)
	}
}
