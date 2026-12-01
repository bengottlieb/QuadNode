import Foundation
import QuadModels
import QuadSessions

/// Turns, tool calls and subagents on a time axis: the main agent's lane, then one lane per subagent.
struct Timeline: Sendable, Hashable {
	struct Span: Sendable, Hashable, Identifiable {
		enum Kind: Sendable, Hashable {
			case turn, tool(ToolPhrase.Category), subagent
		}

		let id: String
		let kind: Kind
		let title: String
		let start: Date
		let end: Date
		let turnNumber: Int
		/// The turn's id (its prompt row), to show it in Compact.
		let turnId: String
		var isError = false
		/// No result yet: ends at `liveUntil` while the session runs, else where it started.
		var isOpen = false

		var duration: TimeInterval { end.timeIntervalSince(start) }
	}

	struct Lane: Sendable, Hashable, Identifiable {
		let id: String
		let title: String
		var spans: [Span]
	}

	/// One band per turn, spanning all lanes.
	let turns: [Span]
	/// The main agent first.
	let lanes: [Lane]
	let axis: TimelineAxis

	var isEmpty: Bool { turns.isEmpty }

	/// Rows without a timestamp are left out. `liveUntil` (now, while a turn is running) ends the last turn
	/// and the calls still waiting for a result; otherwise those calls end where they started.
	init(_ rows: [TranscriptRow], liveUntil: Date? = nil, longestGap: TimeInterval = TimelineAxis.longestGap) {
		var turns: [Span] = []
		var main = Lane(id: "main", title: "Main", spans: [])
		var subagents: [Lane] = []
		var sidechain: [(span: Span, start: Date)] = []
		let allTurns = TranscriptTurn.turns(rows)
		for turn in allTurns {
			guard let interval = turn.interval else { continue }
			let ran = turn.summary?.durationMs.map { interval.start.addingTimeInterval(Double($0) / 1_000) }
			let live = turn.id == allTurns.last?.id ? liveUntil : nil
			let end = max(interval.end, ran ?? interval.end, live ?? interval.end)
			turns.append(Span(id: turn.id, kind: .turn, title: turn.prompt.map(TurnOutline.firstLine) ?? "Before the first prompt", start: interval.start, end: end, turnNumber: turn.number, turnId: turn.id))
			for row in turn.rows {
				guard case .tool(let call) = row.kind, let start = row.date else { continue }
				let category = ToolPhrase.Category(call.name)
				let span = Span(id: call.id, kind: category == .subagent && !row.isSidechain ? .subagent : .tool(category), title: ToolPhrase.phrase(call), start: start, end: max(start, call.finishedAt ?? live ?? start), turnNumber: turn.number, turnId: turn.id, isError: call.isError, isOpen: call.result == nil)
				if row.isSidechain {
					sidechain.append((span, start))
				} else if span.kind == .subagent {
					subagents.append(Lane(id: call.id, title: ToolSummary.summary(name: call.name, input: call.input) ?? "Subagent", spans: [span]))
				} else {
					main.spans.append(span)
				}
			}
		}
		// A subagent's own tool calls go to the lane of the subagent running when they started.
		for (span, start) in sidechain {
			if let lane = subagents.lastIndex(where: { $0.spans[0].start <= start && start <= $0.spans[0].end }) {
				subagents[lane].spans.append(span)
			} else {
				main.spans.append(span)
			}
		}
		self.turns = turns
		lanes = [main] + subagents
		axis = TimelineAxis(turns: turns.map { DateInterval(start: $0.start, end: $0.end) }, longestGap: longestGap)
	}
}
