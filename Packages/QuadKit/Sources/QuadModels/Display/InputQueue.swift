import Foundation

/// Replays a transcript's `queue-operation` lines to find what's still queued: input the owner sent that the agent
/// hasn't taken up (dequeued as a `user` entry, or absorbed mid-turn as a `queued_command` attachment) or that
/// wasn't removed. `enqueue`/`dequeue` carry no id, so pairing is by content and order (docs/protocol.md §1):
/// - `dequeue` takes the item whose text the next `user` entry has, else the oldest that isn't a task
///   notification (the CLI runs prompts before notifications), else the oldest.
/// - `remove` takes the oldest item with its `content` (the oldest of all when it has none: older CLIs);
///   the attachment with the same `source_uuid` as its `commandUuid` then resolves nothing more, and vice versa.
/// - Unknown operations are ignored; a line seen before (a tail overlapping a read) counts once.
struct InputQueue {
	private(set) var items: [QueueOperation] = []
	/// `commandUuid`/`source_uuid`s that one half (remove or attachment) already resolved.
	private var resolvedIDs: Set<String> = []
	/// Attachments without a `source_uuid` (older CLIs) that resolved an item before their contentless `remove`.
	private var unnamedAbsorptions = 0
	private var seen: Set<TranscriptUnknownEntry> = []

	init(_ entries: [TranscriptEntry]) {
		for index in entries.indices {
			switch entries[index] {
			case .unknown(let entry):
				guard let operation = QueueOperation(entry), seen.insert(entry).inserted else { continue }
				apply(operation, next: Self.nextUserTexts(in: entries, after: index))
			case .attachment(let attachment):
				guard let command = attachment.queuedCommand else { continue }
				absorb(command.prompt, id: attachment.attachment["source_uuid"]?.stringValue)
			default:
				continue
			}
		}
	}

	private mutating func apply(_ operation: QueueOperation, next: [String]) {
		switch operation.operation {
		case "enqueue":
			items.append(operation)
		case "dequeue":
			let index = items.firstIndex { $0.content.map(next.contains) == true } ?? items.firstIndex { !$0.isTaskNotification } ?? items.indices.first
			if let index { items.remove(at: index) }
		case "remove":
			remove(operation)
		default:
			break
		}
	}

	private mutating func remove(_ operation: QueueOperation) {
		if let id = operation.commandUUID {
			guard resolvedIDs.remove(id) == nil else { return }
			resolvedIDs.insert(id)
		} else if operation.content == nil, unnamedAbsorptions > 0 {
			unnamedAbsorptions -= 1
			return
		}
		let index = operation.content.map { content in items.firstIndex { $0.content == content } } ?? items.indices.first
		if let index { items.remove(at: index) }
	}

	private mutating func absorb(_ prompt: String, id: String?) {
		if let id, resolvedIDs.remove(id) != nil { return }
		guard let index = items.firstIndex(where: { $0.content == prompt }) else { return }
		items.remove(at: index)
		if let id { resolvedIDs.insert(id) } else { unnamedAbsorptions += 1 }
	}

	/// The text of the first `user` entry (not tool results) before the next queue operation: whole, and per block.
	private static func nextUserTexts(in entries: [TranscriptEntry], after index: Int) -> [String] {
		for entry in entries[(index + 1)...] {
			switch entry {
			case .unknown(let entry) where entry.type == "queue-operation":
				return []
			case .user(let message) where !message.message.content.contains(where: { if case .toolResult = $0 { true } else { false } }):
				let texts = message.message.content.compactMap { if case .text(let text) = $0 { text } else { nil } }
				return [texts.joined(separator: "\n")] + texts
			default:
				continue
			}
		}
		return []
	}
}
