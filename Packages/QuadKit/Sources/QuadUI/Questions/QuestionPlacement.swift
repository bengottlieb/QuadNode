import Foundation
import QuadModels

/// Which question card can still be answered by a prompt: only the newest.
enum QuestionPlacement {
	/// The newest main-agent AskUserQuestion with no result yet and no prompt (typed or queued) after it; a newer answered
	/// one closes it. Subagents' questions never count.
	static func answerableID(_ items: [TranscriptDisplayItem]) -> String? {
		for item in items.reversed() {
			guard case .row(let row) = item, !row.isSidechain else { continue }
			if row.isPrompt { return nil }
			if case .queuedPrompt = row.kind { return nil }
			if case .tool(let call) = row.kind, call.askUserQuestion != nil { return call.result == nil ? row.id : nil }
		}
		return nil
	}
}
