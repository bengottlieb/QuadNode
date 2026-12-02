import Foundation
import Testing
import QuadModels
@testable import QuadSessions
@testable import QuadUI

/// Read-only probe: do a real transcript's typed prompts all show as user bubbles? Compares the prompts on the
/// active path (user entries with a typed prompt, plus human `queued_command` attachments) with the fold's
/// main-agent user bubbles. Runs only with `QUADNODE_PROBE=1`, on `QUADNODE_PROBE_TRANSCRIPT` (a .jsonl path)
/// or else the 5 most recently modified transcripts. Prints counts only, never transcript text.
struct TranscriptPromptProbeTests {
	static let isEnabled = ProcessInfo.processInfo.environment["QUADNODE_PROBE"] == "1"

	@Test(.enabled(if: isEnabled, "set QUADNODE_PROBE=1"))
	func typedPromptsShowAsUserBubbles() async throws {
		for url in Self.transcripts() {
			let entries = try JSONLines.lines(in: Data(contentsOf: url)).compactMap { try? JSONLines.decode(TranscriptEntry.self, from: $0) }
			var typed: [String] = []
			var queued = 0
			for entry in Transcript.activePath(entries) {
				switch entry {
				case .user(let message):
					if let prompt = message.typedPrompt { typed.append(prompt) }
				case .attachment(let attachment):
					guard let command = attachment.queuedCommand, command.isHumanPrompt else { continue }
					typed.append(command.prompt.trimmingCharacters(in: .whitespacesAndNewlines))
					queued += 1
				default:
					continue
				}
			}
			let fold = await TranscriptFold.build(sessionId: url.lastPathComponent, entries: entries)
			let bubbles = fold.items.filter { !$0.isSidechain }.compactMap { row -> String? in
				switch row.kind {
				case .user(let text), .queuedPrompt(let text): text.trimmingCharacters(in: .whitespacesAndNewlines)
				default: nil
				}
			}
			let missing = typed.filter { !bubbles.contains($0) }.count
			let tagged = bubbles.filter { $0.hasPrefix("<") }.count
			let events = fold.items.filter { if case .event = $0.kind { !$0.isSidechain } else { false } }.count
			print("probe \(url.lastPathComponent): typed \(typed.count) (queued \(queued)) · bubbles \(bubbles.count) (tag-wrapped \(tagged)) · event rows \(events) · missing \(missing)")
			#expect(missing == 0, "\(url.lastPathComponent): \(missing) typed prompts have no bubble")
			#expect(tagged == 0, "\(url.lastPathComponent): \(tagged) bubbles are tag-wrapped")
		}
	}

	static func transcripts() -> [URL] {
		if let path = ProcessInfo.processInfo.environment["QUADNODE_PROBE_TRANSCRIPT"] { return [URL(filePath: path)] }
		let manager = FileManager.default
		let projects = manager.homeDirectoryForCurrentUser.appending(path: ".claude/projects")
		let folders = (try? manager.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)) ?? []
		let files = folders.flatMap { folder in
			((try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).filter { $0.pathExtension == "jsonl" }
		}
		let dated = files.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
		return dated.sorted { $0.1 > $1.1 }.prefix(5).map(\.0)
	}
}
