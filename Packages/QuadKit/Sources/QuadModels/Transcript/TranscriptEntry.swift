import Foundation

/// One line of `~/.claude/projects/<encoded-cwd>/<session-id>.jsonl`.
/// Decoding never throws for a JSON object: unknown types, or known types missing required fields,
/// become `.unknown` with the raw JSON kept.
public enum TranscriptEntry: Sendable, Hashable {
	case user(TranscriptMessage)
	case assistant(TranscriptMessage)
	case system(TranscriptSystemEntry)
	case attachment(TranscriptAttachment)
	case customTitle(sessionId: String?, title: String)
	case agentName(sessionId: String?, name: String)
	case lastPrompt(sessionId: String?, prompt: String?, leafUuid: String?)
	/// A `permission-mode` line: the session's permission mode changed (e.g. to `plan`) since its last user entry.
	case permissionMode(sessionId: String?, mode: String)
	/// Legacy (older CLI versions); not seen in current transcripts.
	case summary(summary: String, leafUuid: String?)
	case unknown(TranscriptUnknownEntry)

	public var type: String {
		switch self {
		case .user: "user"
		case .assistant: "assistant"
		case .system: "system"
		case .attachment: "attachment"
		case .customTitle: "custom-title"
		case .agentName: "agent-name"
		case .lastPrompt: "last-prompt"
		case .permissionMode: "permission-mode"
		case .summary: "summary"
		case .unknown(let entry): entry.type
		}
	}

	/// Chain fields, for entries that have them.
	public var envelope: TranscriptEnvelope? {
		switch self {
		case .user(let message), .assistant(let message): message.envelope
		case .system(let entry): entry.envelope
		case .attachment(let entry): entry.envelope
		case .unknown(let entry): entry.envelope
		case .customTitle, .agentName, .lastPrompt, .permissionMode, .summary: nil
		}
	}
}

extension TranscriptEntry: Decodable {
	private enum Keys: String, CodingKey {
		case type, sessionId, customTitle, agentName, lastPrompt, leafUuid, summary, permissionMode
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		let type = (try? container.decode(String.self, forKey: .type)) ?? ""
		let sessionId = try? container.decode(String.self, forKey: .sessionId)
		let leafUuid = try? container.decode(String.self, forKey: .leafUuid)
		switch type {
		case "user", "assistant":
			guard let message = try? TranscriptMessage(from: decoder) else { break }
			self = type == "user" ? .user(message) : .assistant(message)
			return
		case "system":
			if let entry = try? TranscriptSystemEntry(from: decoder) { self = .system(entry); return }
		case "attachment":
			if let entry = try? TranscriptAttachment(from: decoder) { self = .attachment(entry); return }
		case "custom-title":
			if let title = try? container.decode(String.self, forKey: .customTitle) { self = .customTitle(sessionId: sessionId, title: title); return }
		case "agent-name":
			if let name = try? container.decode(String.self, forKey: .agentName) { self = .agentName(sessionId: sessionId, name: name); return }
		case "last-prompt":
			let prompt = try? container.decode(String.self, forKey: .lastPrompt)
			guard prompt != nil || leafUuid != nil else { break }
			self = .lastPrompt(sessionId: sessionId, prompt: prompt, leafUuid: leafUuid)
			return
		case "permission-mode":
			if let mode = try? container.decode(String.self, forKey: .permissionMode) { self = .permissionMode(sessionId: sessionId, mode: mode); return }
		case "summary":
			if let summary = try? container.decode(String.self, forKey: .summary) { self = .summary(summary: summary, leafUuid: leafUuid); return }
		default:
			break
		}
		self = .unknown(TranscriptUnknownEntry(type: type, envelope: try? TranscriptEnvelope(from: decoder), raw: decoder.rawJSON()))
	}
}
