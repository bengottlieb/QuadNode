import Foundation
import QuadModels
import QuadSessions

/// A Codex session followed on another node: its mirror holds `CodexTranscriptLine`s, kept raw because a later line
/// replaces the earlier one for the same item, so every rebuild reads them all again.
extension TranscriptModel {
	/// A remote session has something to show: entries, or a Codex session's lines.
	var hasRemoteHistory: Bool { !entries.isEmpty || !codexLines.isEmpty }

	/// Keeps a Codex session's new lines; returns whether there were any.
	func addCodexLines(_ lines: [Data]) -> Bool {
		codexLines += lines
		return !lines.isEmpty
	}

	/// The fold of everything held: a Codex session's lines, else the entries.
	func rebuiltFold(omitsEarlierHistory: Bool) async -> TranscriptFold {
		guard !codexLines.isEmpty else { return await TranscriptFold.build(sessionId: session.id, entries: entries, omitsEarlierHistory: omitsEarlierHistory) }
		return await TranscriptFold.build(codexLines: codexLines, omitsEarlierHistory: omitsEarlierHistory)
	}
}

extension TranscriptFold {
	@concurrent static func build(codexLines: [Data], omitsEarlierHistory: Bool) async -> TranscriptFold {
		var fold = TranscriptFold()
		if omitsEarlierHistory { fold.append(.notice("Earlier history isn't loaded"), id: "earlier-history", date: nil) }
		fold.append(history: CodexTranscriptLine.items(fromLines: codexLines))
		return fold
	}
}
