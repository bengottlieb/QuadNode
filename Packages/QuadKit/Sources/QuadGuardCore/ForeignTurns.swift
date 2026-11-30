import Foundation

/// Decides whether entries appended since a process's record show another process continuing the
/// conversation. Only positive evidence counts; everything ambiguous is treated as this process's own.
enum ForeignTurns {
	/// Evidence is either
	/// - a submitted prompt whose `promptId` this process never submitted, or
	/// - a prompt or model reply written by a different kind of client (`entrypoint`) than this process.
	/// Metadata, system entries, attachments, tool results, meta/command/notification user entries and
	/// entries without the needed fields never count.
	static func found(in entries: [TurnEntry], sessionId: String, ownPromptIds: Set<String>, ownEntrypoint: String?) -> Bool {
		entries.contains { entry in
			guard entry.kind != .other, entry.sessionId == nil || entry.sessionId == sessionId else { return false }
			if entry.kind == .prompt, let promptId = entry.promptId, !ownPromptIds.contains(promptId) { return true }
			if let ownEntrypoint, let entrypoint = entry.entrypoint, !ownEntrypoint.isEmpty, entrypoint != ownEntrypoint { return true }
			return false
		}
	}
}

/// The guard's answer to one hook call.
public enum GuardDecision: Sendable, Hashable {
	case allow
	case block(reason: String)
}
