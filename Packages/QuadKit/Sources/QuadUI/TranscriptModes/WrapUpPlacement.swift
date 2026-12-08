import Foundation
import QuadModels

extension ToolCall {
	/// The desktop app's turn-ending box, when this is its `wrap_up` call.
	var wrapUp: WrapUp? { WrapUp(toolName: name, input: input) }
}

extension TranscriptRow {
	/// A main-agent `wrap_up` call, shown as its own card rather than as a tool.
	var wrapUp: WrapUp? {
		guard !isSidechain, case .tool(let call) = kind else { return nil }
		return call.wrapUp
	}
}

/// The agent calls `wrap_up` and then writes its reply, but the desktop app shows the box under the reply.
/// So each turn's wrap-up cards move to just after its last main-agent text (or stay put when no text follows them).
enum WrapUpPlacement {
	static func afterReplies(_ rows: [TranscriptRow]) -> [TranscriptRow] {
		guard rows.contains(where: { $0.wrapUp != nil }) else { return rows }
		return TranscriptTurn.turns(rows).flatMap { turn in placed(turn.rows) }
	}

	/// The newest box with a question that no prompt (typed or queued) follows yet; a later box without one closes it.
	static func answerableID(_ items: [TranscriptDisplayItem]) -> String? {
		for item in items.reversed() {
			guard case .row(let row) = item else { continue }
			if row.isPrompt { return nil }
			if case .queuedPrompt = row.kind { return nil }
			if let wrapUp = row.wrapUp { return wrapUp.ask == nil ? nil : row.id }
		}
		return nil
	}

	private static func placed(_ rows: [TranscriptRow]) -> [TranscriptRow] {
		guard let reply = rows.lastIndex(where: { !$0.isSidechain && $0.isAssistantText }) else { return rows }
		let moving = rows[..<reply].filter { $0.wrapUp != nil }
		guard !moving.isEmpty else { return rows }
		let movingIDs = Set(moving.map(\.id))
		var result = rows.filter { !movingIDs.contains($0.id) }
		let replyIndex = result.firstIndex { $0.id == rows[reply].id } ?? result.endIndex - 1
		result.insert(contentsOf: moving, at: replyIndex + 1)
		return result
	}
}
