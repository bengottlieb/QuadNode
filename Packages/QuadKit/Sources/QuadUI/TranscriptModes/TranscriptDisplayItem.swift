import Foundation
import QuadModels

/// What the transcript list shows in the Full, Compact and Messages modes: a row, or (Compact)
/// a run of tool calls collapsed to one line.
enum TranscriptDisplayItem: Sendable, Hashable, Identifiable {
	case row(TranscriptRow)
	case tools(ToolGroup)

	var id: String {
		switch self {
		case .row(let row): row.id
		case .tools(let group): group.id
		}
	}

	/// Modes other than Full, Compact and Messages aren't lists of rows; they get every row.
	static func items(_ rows: [TranscriptRow], mode: TranscriptMode) -> [TranscriptDisplayItem] {
		switch mode {
		case .compact: compact(rows)
		case .messages: messages(rows).map(Self.row)
		default: rows.map(Self.row)
		}
	}

	/// Messages, notices and errors; each run of main-agent tool calls becomes one group. Thinking,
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
			case .tool(let call):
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

	/// Each prompt and the agent's last text of its turn, plus errors and failed turns' footnotes.
	static func messages(_ rows: [TranscriptRow]) -> [TranscriptRow] {
		TranscriptTurn.turns(rows).flatMap { turn -> [TranscriptRow] in
			let reply = turn.rows.last { !$0.isSidechain && $0.isAssistantText }
			return turn.rows.filter { row in
				guard !row.isSidechain else { return false }
				switch row.kind {
				case .user, .error: return true
				case .assistant: return row.id == reply?.id
				case .turnEnd(let summary): return summary.isError
				default: return false
				}
			}
		}
	}
}
