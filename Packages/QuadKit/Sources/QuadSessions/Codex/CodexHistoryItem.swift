import Foundation
import QuadModels

/// A single app-server history item can contribute multiple rows, e.g. a patch touching several files.
struct CodexHistoryItem {
	let raw: JSONValue
	let id: String
	let date: Date?
	let completedAt: Date?

	static func decode(_ item: JSONValue, turnID: String, date: Date?, completedAt: Date? = nil) -> [TranscriptItem] {
		guard let id = item["id"]?.stringValue else { return [] }
		return Self(raw: item, id: "\(turnID)/\(id)", date: date, completedAt: completedAt).rows()
	}

	private func rows() -> [TranscriptItem] {
		let kind: TranscriptItem.Kind
		switch raw["type"]?.stringValue {
		case "userMessage":
			let parts = raw["content"]?.arrayValue?.compactMap(Self.userInput) ?? []
			guard !parts.isEmpty else { return [] }
			kind = .userText(parts.joined(separator: "\n"))
		case "agentMessage", "plan":
			if raw["type"] == .string("agentMessage"), let notice = moderationNotice() {
				kind = .systemNotice(notice)
				break
			}
			guard let text = raw["text"]?.stringValue, !text.isEmpty else { return [] }
			kind = .assistantText(text)
		case "reasoning":
			let summary = raw["summary"]?.arrayValue?.compactMap(\.stringValue).joined(separator: "\n") ?? ""
			guard !summary.isEmpty else { return [] }
			kind = .thinking(summary)
		case "enteredReviewMode", "exitedReviewMode":
			guard let review = raw["review"]?.stringValue, !review.isEmpty else { return [] }
			kind = .systemNotice(review)
		case "subAgentActivity":
			guard let path = raw["agentPath"]?.stringValue, let activity = raw["kind"]?.stringValue else { return [] }
			kind = .systemNotice("Subagent \(path) \(activity)")
		case "contextCompaction":
			kind = .systemNotice("Context compacted")
		case "fileChange":
			return fileChanges()
		default:
			return toolRows()
		}
		return [TranscriptItem(id: id, date: date, kind: kind)]
	}

	/// All history endpoints share this adapter. Only an explicit, understood display policy may reveal a moderated reply.
	private func moderationNotice() -> String? {
		guard let moderation = raw["moderation"], moderation != .null else { return nil }
		let display = moderation["display"]
		if display == nil || display == .null, moderation["moderated"] == .bool(false) { return nil }
		if display?["version"] == .number(1) {
			switch display?["mode"]?.stringValue {
			case "show": return nil
			case "hide" where display?["replacement"]?["kind"] == .string("wellbeingPromptHelpline"):
				return "Open this session in the desktop app to view the support message."
			default: break
			}
		}
		return "This message is unavailable."
	}

	private static func userInput(_ input: JSONValue) -> String? {
		switch input["type"]?.stringValue {
		case "text": input["text"]?.stringValue
		case "skill", "mention": input["name"]?.stringValue
		case "image", "localImage": "[Image]"
		case "audio", "localAudio": "[Audio]"
		default: nil
		}
	}
}
