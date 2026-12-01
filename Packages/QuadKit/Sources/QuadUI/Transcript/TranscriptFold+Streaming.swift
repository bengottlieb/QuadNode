import Foundation
import QuadModels

/// `stream_event` partials: rows that grow live and are replaced by the final assistant message.
extension TranscriptFold {
	mutating func applyPartial(_ event: PartialEvent) {
		isTurnRunning = true
		switch event {
		case .messageStart(let message):
			counter += 1
			streamMessageId = message.id ?? "stream-\(counter)"
			streamBlocks.removeAll()
			streamJSON.removeAll()
		case .contentBlockStart(let index, let block):
			startBlock(index: index, block: block)
		case .contentBlockDelta(let index, let delta):
			applyDelta(delta, at: index)
		case .contentBlockStop(let index):
			stopBlock(index: index)
		default:
			break
		}
	}

	private mutating func startBlock(index: Int, block: ContentBlock) {
		let id = "\(streamMessageId)#\(index)"
		switch block {
		case .text(let text):
			append(.assistant(text, isStreaming: true), id: id)
			openStreamRows.append(items.count - 1)
		case .thinking(let text, _):
			append(.thinking(text, isStreaming: true), id: id)
			openStreamRows.append(items.count - 1)
		case .toolUse(let use):
			guard toolIndex[use.id] == nil else { streamBlocks[index] = toolIndex[use.id]; return }
			append(.tool(ToolCall(id: use.id, name: use.name, input: use.input, isStreaming: true)), id: use.id)
			toolIndex[use.id] = items.count - 1
		default:
			return
		}
		streamBlocks[index] = items.count - 1
	}

	private mutating func applyDelta(_ delta: PartialDelta, at index: Int) {
		guard let row = streamBlocks[index] else { return }
		switch (delta, items[row].kind) {
		case (.text(let more), .assistant(let text, let streaming)):
			items[row].kind = .assistant(text + more, isStreaming: streaming)
		case (.thinking(let more), .thinking(let text, let streaming)):
			items[row].kind = .thinking(text + more, isStreaming: streaming)
		case (.inputJSON(let fragment), .tool):
			streamJSON[index, default: ""] += fragment
		default:
			break
		}
	}

	private mutating func stopBlock(index: Int) {
		guard let row = streamBlocks[index] else { return }
		switch items[row].kind {
		case .assistant(let text, _):
			items[row].kind = .assistant(text, isStreaming: false)
		case .thinking(let text, _):
			items[row].kind = .thinking(text, isStreaming: false)
		case .tool(var call):
			if let json = streamJSON[index], let input = try? JSONLines.decode(JSONValue.self, from: json) {
				call.input = input
			}
			call.isStreaming = false
			items[row].kind = .tool(call)
		default:
			break
		}
	}
}
