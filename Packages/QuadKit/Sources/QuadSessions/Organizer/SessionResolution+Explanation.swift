import Foundation
import QuadModels

/// Why a session is unresolved and what resolves it, in full sentences: the tooltip of its sidebar row and board card.
extension SessionResolution {
	/// "Unresolved: this session is still running …", "Unresolved: this is the newest session in its working copy, which
	/// has uncommitted changes. Commit or discard them to resolve it.", or both; nil when resolved.
	public var explanation: String? {
		var sentences: [String] = []
		if isRunning { sentences.append("this session is still running a turn or background work, or waiting for you mid-turn.") }
		if let changes, let pending = changes.summary {
			let lead = isRunning ? "It's also the newest session" : "this is the newest session"
			sentences.append("\(lead) in its working copy, which has \(pending.prefix(1).lowercased() + pending.dropFirst()). \(Self.remedy(for: changes))")
		}
		return sentences.isEmpty ? nil : "Unresolved: " + sentences.joined(separator: " ")
	}

	/// What to do about the pending changes.
	static func remedy(for changes: PendingChanges) -> String {
		switch (changes.hasUncommitted, changes.unpushedCount) {
		case (true, 0): "Commit or discard them to resolve it."
		case (true, _): "Commit or discard the changes and push the commits to resolve it."
		case (false, 1): "Push it to resolve it."
		default: "Push them to resolve it."
		}
	}
}
