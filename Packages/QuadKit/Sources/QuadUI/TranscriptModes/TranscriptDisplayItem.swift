import Foundation
import QuadModels

/// What the transcript list shows in the Full, Compact and Messages modes: a row, (Compact) a run of tool
/// calls collapsed to one line, or (Compact, Messages) the agent's reply that ends a turn, with its footer.
enum TranscriptDisplayItem: Sendable, Hashable, Identifiable {
	case row(TranscriptRow)
	case tools(ToolGroup)
	case reply(TranscriptRow)

	var id: String {
		switch self {
		case .row(let row), .reply(let row): row.id
		case .tools(let group): group.id
		}
	}

	/// Modes other than Full, Compact and Messages aren't lists of rows; they get every row. While a turn
	/// runs (`isRunning`) its latest text isn't a reply yet.
	static func items(_ rows: [TranscriptRow], mode: TranscriptMode, isRunning: Bool = false) -> [TranscriptDisplayItem] {
		let rows = WrapUpPlacement.afterReplies(rows)
		return switch mode {
		case .compact: markingReplies(compact(rows), rows: rows, isRunning: isRunning)
		case .messages: markingReplies(messages(rows).map(Self.row), rows: rows, isRunning: isRunning)
		default: rows.map(Self.row)
		}
	}

	/// Each finished turn's last main-agent text becomes a `.reply`.
	static func markingReplies(_ items: [TranscriptDisplayItem], rows: [TranscriptRow], isRunning: Bool) -> [TranscriptDisplayItem] {
		var turns = TranscriptTurn.turns(rows)
		if isRunning, !turns.isEmpty { turns.removeLast() }
		let replies = Set(turns.compactMap { turn in turn.rows.last { !$0.isSidechain && $0.isAssistantText && !$0.isStreaming }?.id })
		return items.map { item in
			if case .row(let row) = item, replies.contains(row.id) { .reply(row) } else { item }
		}
	}

	/// Messages, notices and errors; each run of main-agent tool calls becomes one group (wrap-up boxes and questions
	/// to the user stay rows). Thinking,
	/// turn footnotes and subagent rows are left out (a subagent shows as its Agent call).
	static func compact(_ rows: [TranscriptRow]) -> [TranscriptDisplayItem] {
		var items: [TranscriptDisplayItem] = []
		var run: [ToolCall] = []
		func closeRun() {
			guard let first = run.first else { return }
			items.append(.tools(ToolGroup(id: "group-" + first.id, calls: run)))
			run = []
		}
		for row in rows where !row.isSidechain {
			switch row.kind {
			case .tool(let call) where call.wrapUp == nil && call.askUserQuestion == nil:
				run.append(call)
			case .thinking, .turnEnd:
				continue
			default:
				closeRun()
				items.append(.row(row))
			}
		}
		closeRun()
		return items
	}

	/// Each prompt (including those sent mid-turn), the user's own slash and `!` commands, the agent's last text of its turn,
	/// its wrap-up boxes and questions to the user, plus errors and failed turns' footnotes.
	static func messages(_ rows: [TranscriptRow]) -> [TranscriptRow] {
		TranscriptTurn.turns(rows).flatMap { turn -> [TranscriptRow] in
			let reply = turn.rows.last { !$0.isSidechain && $0.isAssistantText }
			return turn.rows.filter { row in
				guard !row.isSidechain else { return false }
				switch row.kind {
				case .user, .queuedPrompt, .userImage, .error: return true
				case .event(let event): return event.isUserAction
				case .assistant: return row.id == reply?.id
				case .tool(let call): return row.wrapUp != nil || call.askUserQuestion != nil
				case .turnEnd(let summary): return summary.isError
				default: return false
				}
			}
		}
	}
}
