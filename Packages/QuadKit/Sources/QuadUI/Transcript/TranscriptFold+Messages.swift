import Foundation
import QuadModels

/// Complete assistant/user messages and turn results.
extension TranscriptFold {
	mutating func applyAssistant(_ message: StreamChatMessage) {
		let isSidechain = message.parentToolUseId != nil
		if message.isAPIErrorMessage || message.error != nil {
			if message.error == "authentication_failed" { needsSignIn = true }
			let text = message.message.content.compactMap { if case .text(let text) = $0 { text } else { nil } }.joined(separator: "\n")
			append(.error(text.isEmpty ? (message.error ?? "API error") : text))
			return
		}
		let prefix = message.uuid ?? message.message.id ?? "assistant-\(counter)"
		for (index, block) in message.message.content.enumerated() {
			let id = "\(prefix)#\(index)"
			switch block {
			case .text(let text):
				finalize(.assistant(text, isStreaming: false), id: id, isSidechain: isSidechain)
			case .thinking(let text, _):
				finalize(.thinking(text, isStreaming: false), id: id, isSidechain: isSidechain)
			case .redactedThinking:
				finalize(.thinking("", isStreaming: false), id: id, isSidechain: isSidechain)
			case .toolUse(let use):
				upsertTool(ToolCall(id: use.id, name: use.name, input: use.input), isSidechain: isSidechain)
			default:
				break
			}
		}
	}

	/// Tool results are attached to their tool calls. User text is not shown from the stream:
	/// prompts typed here are already appended locally by `appendUserText`.
	mutating func applyUser(_ message: StreamChatMessage) {
		for block in message.message.content {
			guard case .toolResult(let result) = block else { continue }
			attach(ToolResult(toolUseId: result.toolUseId, isError: result.isError, text: result.text, structured: message.toolUseResult, images: result.images), isSidechain: message.parentToolUseId != nil)
		}
	}

	mutating func applyResult(_ result: StreamResult) {
		closeOpenStreams()
		isTurnRunning = false
		guard !skipNextTurnFooter else {
			skipNextTurnFooter = false
			if let total = result.totalCostUSD { costSoFar = total }
			return
		}
		if result.isError, result.raw["api_error_status"]?.intValue == 401 { needsSignIn = true }
		let turnCost = result.totalCostUSD.map { max(0, $0 - costSoFar) }
		if let total = result.totalCostUSD { costSoFar = total }
		append(.turnEnd(TurnSummary(result, costUSD: turnCost)))
	}

	/// Replaces the oldest open streamed row of the same kind with the final content, or appends.
	private mutating func finalize(_ kind: TranscriptRow.Kind, id: String, isSidechain: Bool) {
		let match = isSidechain ? nil : openStreamRows.firstIndex { Self.sameKind(items[$0].kind, kind) }
		guard let match else {
			append(kind, id: id, isSidechain: isSidechain)
			return
		}
		let row = openStreamRows.remove(at: match)
		if case .thinking("", _) = kind, case .thinking(let streamed, _) = items[row].kind {
			items[row].kind = .thinking(streamed, isStreaming: false)
		} else {
			items[row].kind = kind
		}
	}

	private static func sameKind(_ lhs: TranscriptRow.Kind, _ rhs: TranscriptRow.Kind) -> Bool {
		switch (lhs, rhs) {
		case (.assistant, .assistant), (.thinking, .thinking): true
		default: false
		}
	}

	/// Adds a tool call, or updates the input of one already shown (e.g. streamed).
	mutating func upsertTool(_ call: ToolCall, isSidechain: Bool, date: Date? = .now) {
		guard let row = toolIndex[call.id], case .tool(var existing) = items[row].kind else {
			append(.tool(call), id: call.id, isSidechain: isSidechain, date: date)
			toolIndex[call.id] = items.count - 1
			return
		}
		existing.name = call.name
		existing.input = call.input
		existing.isStreaming = false
		items[row].kind = .tool(existing)
	}

	/// Attaches a result to its tool call; a result without a known call gets its own row.
	mutating func attach(_ result: ToolResult, isSidechain: Bool, date: Date? = .now) {
		guard let row = toolIndex[result.toolUseId], case .tool(var call) = items[row].kind else {
			upsertTool(ToolCall(id: result.toolUseId, name: "Tool result", input: .null, result: result, finishedAt: date), isSidechain: isSidechain, date: date)
			return
		}
		call.result = result
		call.finishedAt = date
		items[row].kind = .tool(call)
	}
}
