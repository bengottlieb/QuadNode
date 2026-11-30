import Foundation
import QuadModels

extension TranscriptMessage {
	/// The text the user typed, or nil for injected/meta entries, tool results and command wrappers.
	var typedPrompt: String? {
		guard envelope.isMeta != true, envelope.isSidechain != true, envelope.isCompactSummary != true else { return nil }
		for case .text(let text) in message.content {
			let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
			if !trimmed.isEmpty, !trimmed.hasPrefix("<") { return trimmed }
		}
		return nil
	}
}
