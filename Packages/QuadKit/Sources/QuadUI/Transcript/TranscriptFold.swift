import Foundation
import QuadModels

/// Pure state machine that folds stream-json messages and transcript items into displayable
/// `TranscriptRow`s, plus the pending permission requests and turn state. No I/O; fully testable.
public struct TranscriptFold: Sendable {
	public internal(set) var items: [TranscriptRow] = []
	/// `can_use_tool` requests awaiting an answer, oldest first.
	public internal(set) var pendingApprovals: [PendingApproval] = []
	public internal(set) var isTurnRunning = false
	/// The CLI reported an authentication failure.
	public internal(set) var needsSignIn = false
	public internal(set) var sessionId: String?
	public internal(set) var model: String?
	/// The last prompt a UserPromptSubmit hook refused (cleared by the next prompt).
	public internal(set) var blockedPrompt: BlockedPrompt?
	/// The CLI's guess at the next prompt, sent after a turn (cleared by the next prompt): the composer's placeholder.
	public internal(set) var promptSuggestion: String?

	/// tool_use id → index in `items`.
	var toolIndex: [String: Int] = [:]
	/// Streaming content block index → index in `items`, for the message being streamed.
	var streamBlocks: [Int: Int] = [:]
	/// Accumulated `input_json_delta` fragments per streaming block index.
	var streamJSON: [Int: String] = [:]
	/// Streamed text/thinking rows not yet replaced by their final assistant message, oldest first.
	var openStreamRows: [Int] = []
	var streamMessageId = "stream"
	var counter = 0
	/// The process's cumulative `total_cost_usd` at the previous result.
	var costSoFar = 0.0
	/// A blocked prompt's text, not yet handed back to the composer.
	var unsentPrompt: String?
	/// The next `result` closes a blocked prompt (`num_turns: 0`): no footnote for it.
	var skipNextTurnFooter = false

	public init() {}

	/// Applies one stdout message from the CLI.
	public mutating func apply(_ message: StreamMessage) {
		switch message {
		case .systemInit(let info):
			sessionId = info.sessionId
			model = info.model
		case .system(let notice) where notice.subtype == "compact_boundary":
			append(.notice("Conversation compacted"))
		case .system(let notice) where notice.promptBlockReason != nil:
			applyPromptBlocked(reason: notice.promptBlockReason ?? "")
		case .system(let notice) where notice.subtype == "permission_denied":
			let text = notice.raw["message"]?.stringValue ?? "Permission denied"
			append(.notice(text.strippingANSI))
		case .partial(let partial) where partial.parentToolUseId == nil:
			applyPartial(partial.event)
		case .assistant(let message):
			applyAssistant(message)
		case .user(let message):
			applyUser(message)
		case .result(let result):
			applyResult(result)
		case .controlRequest(let request):
			if case .canUseTool(let permission) = request.body {
				pendingApprovals.append(PendingApproval(control: request, request: permission))
			}
		case .controlCancelRequest(let requestId):
			resolveApproval(requestId)
		case .promptSuggestion(let text):
			promptSuggestion = text
		default:
			break
		}
	}

	/// A prompt the user just sent; starts a turn, or (sent while one runs) the CLI absorbs it into the
	/// running turn without any stdout event for it (docs/protocol.md §1, `queued_command`).
	public mutating func appendUserText(_ text: String) {
		append(isTurnRunning ? .queuedPrompt(text) : .user(text))
		isTurnRunning = true
		blockedPrompt = nil
		promptSuggestion = nil
	}

	public mutating func appendError(_ text: String) {
		append(.error(text))
	}

	/// Removes an answered (or withdrawn) permission request from the queue.
	public mutating func resolveApproval(_ requestId: String) {
		pendingApprovals.removeAll { $0.id == requestId }
	}

	/// The process ended: nothing is running or pending any more.
	public mutating func finishProcess() {
		closeOpenStreams()
		costSoFar = 0
		isTurnRunning = false
		pendingApprovals.removeAll()
	}

	/// Live rows are stamped with their arrival time; history passes its entries' timestamps.
	mutating func append(_ kind: TranscriptRow.Kind, id: String? = nil, isSidechain: Bool = false, date: Date? = .now) {
		counter += 1
		items.append(TranscriptRow(id: id ?? "local-\(counter)", kind: kind, isSidechain: isSidechain, date: date))
	}

	/// Marks every still-streaming row as finished (turn ended or process exited).
	mutating func closeOpenStreams() {
		for index in items.indices where items[index].isStreaming {
			switch items[index].kind {
			case .assistant(let text, _): items[index].kind = .assistant(text, isStreaming: false)
			case .thinking(let text, _): items[index].kind = .thinking(text, isStreaming: false)
			case .tool(var call): call.isStreaming = false; items[index].kind = .tool(call)
			default: break
			}
		}
		openStreamRows.removeAll()
		streamBlocks.removeAll()
		streamJSON.removeAll()
	}
}
