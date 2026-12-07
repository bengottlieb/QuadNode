import Foundation

/// Token usage of one turn on disk: from a prompt the user typed up to the next one. Transcripts have
/// no cost or duration, only each API response's `message.usage`.
public struct TurnUsage: Sendable, Hashable {
	/// The uuid of the user entry that started the turn; nil for activity before the first prompt.
	public let promptUUID: String?
	public internal(set) var inputTokens = 0
	public internal(set) var outputTokens = 0
	public internal(set) var cacheReadTokens = 0
	public internal(set) var cacheWriteTokens = 0

	init(promptUUID: String?) {
		self.promptUUID = promptUUID
	}

	mutating func add(_ usage: Usage) {
		inputTokens += usage.inputTokens ?? 0
		outputTokens += usage.outputTokens ?? 0
		cacheReadTokens += usage.cacheReadInputTokens ?? 0
		cacheWriteTokens += usage.cacheCreationInputTokens ?? 0
	}
}

public extension Transcript {
	/// Usage per turn of the active path, in order. Each API response is counted once: its content
	/// blocks are separate entries sharing one `message.id`, and the last of them carries the final usage.
	static func turnUsages(_ entries: [TranscriptEntry]) -> [TurnUsage] {
		var turns: [TurnUsage] = []
		var current = TurnUsage(promptUUID: nil)
		var responses: [String: Usage] = [:]
		var order: [String] = []
		func close() {
			for id in order { if let usage = responses[id] { current.add(usage) } }
			if !order.isEmpty || current.promptUUID != nil { turns.append(current) }
			responses = [:]
			order = []
		}
		for entry in activePath(entries) {
			switch entry {
			case .user(let message) where message.isTypedPrompt:
				close()
				current = TurnUsage(promptUUID: message.envelope.uuid)
			case .assistant(let message):
				guard let usage = message.message.usage else { continue }
				let id = message.message.id ?? message.envelope.uuid ?? "\(order.count)"
				if responses[id] == nil { order.append(id) }
				responses[id] = usage
			default:
				continue
			}
		}
		close()
		return turns
	}
}

extension TranscriptMessage {
	/// A prompt the user typed (text or only images): shown as a prompt by `Transcript`, not meta, sidechain or a compact summary.
	var isTypedPrompt: Bool {
		guard envelope.isMeta != true, envelope.isSidechain != true, envelope.isCompactSummary != true else { return false }
		if PromptImage.isImagesOnly(message.content) { return true }
		return message.content.contains { block in
			guard case .text(let text) = block, case .prompt = UserText.parse(text, isHostSynthetic: isHostSynthetic) else { return false }
			return true
		}
	}

	var isHostSynthetic: Bool { turnOrigin == "host_synthetic" }
}
