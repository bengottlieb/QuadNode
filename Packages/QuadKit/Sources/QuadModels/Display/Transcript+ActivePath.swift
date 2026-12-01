import Foundation

public extension Transcript {
	/// The chained entries of the visible history, in file order. Rewinds, edits and retries leave
	/// dead branches in a transcript; this keeps only the path from the root to the current leaf.
	///
	/// - Leaf: the `leafUuid` of the last `last-prompt` entry (else the last non-meta chained entry), extended
	///   to its latest descendant, since `last-prompt` is written when a prompt is submitted and lags the file.
	/// - The path follows `parentUuid`, and `logicalParentUuid` across `compact_boundary` entries.
	/// - Parallel tool calls fork the chain (sibling `tool_use` entries of one response, results parented
	///   to their own `tool_use`), so off-path entries of an on-path response and results of on-path
	///   tool calls are kept too.
	///
	/// Metadata entries (custom-title, last-prompt, ...) and sidechain entries are not returned. A transcript
	/// with no uuids at all is returned as its chained entries in file order.
	static func activePath(_ entries: [TranscriptEntry]) -> [TranscriptEntry] {
		let chained = entries.filter { $0.envelope != nil && $0.envelope?.isSidechain != true }
		let graph = ChainGraph(chained)
		guard let anchor = graph.anchor(lastPromptLeaf: entries.lastPromptLeaf) else { return chained }
		var included = graph.path(to: graph.latestDescendant(of: anchor))
		let messageIds = Set(included.compactMap { index -> String? in
			guard case .assistant(let message) = chained[index] else { return nil }
			return message.message.id
		})
		var toolUseIds = Set<String>()
		for (index, entry) in chained.enumerated() {
			let onPath = included.contains(index)
			if !onPath, !entry.belongs(messageIds: messageIds, toolUseIds: toolUseIds) { continue }
			included.insert(index)
			guard case .assistant(let message) = entry else { continue }
			for case .toolUse(let use) in message.message.content { toolUseIds.insert(use.id) }
		}
		return included.sorted().map { chained[$0] }
	}
}

private extension Array where Element == TranscriptEntry {
	var lastPromptLeaf: String? {
		for entry in reversed() { if case .lastPrompt(_, _, let leaf) = entry { return leaf } }
		return nil
	}
}

private extension TranscriptEntry {
	/// An off-path entry that belongs to an on-path response: a sibling block of the same API message,
	/// or the result of one of its tool calls. Relies on file order (calls are written before results).
	func belongs(messageIds: Set<String>, toolUseIds: Set<String>) -> Bool {
		switch self {
		case .assistant(let message):
			return message.message.id.map(messageIds.contains) ?? false
		case .user(let message):
			return message.message.content.contains { block in
				if case .toolResult(let result) = block { toolUseIds.contains(result.toolUseId) } else { false }
			}
		default:
			return false
		}
	}
}
