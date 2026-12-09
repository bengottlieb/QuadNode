import Foundation

/// The `message` object inside user/assistant entries, both on disk and in stream-json.
/// A user message's `content` may be a bare string; it is normalized to a single `.text` block.
public struct APIMessage: Sendable, Hashable {
	public let id: String?
	public let role: String
	public let model: String?
	public let content: [ContentBlock]
	public let stopReason: String?
	public let usage: Usage?

	public init(id: String? = nil, role: String, model: String? = nil, content: [ContentBlock], stopReason: String? = nil, usage: Usage? = nil) {
		self.id = id
		self.role = role
		self.model = model
		self.content = content
		self.stopReason = stopReason
		self.usage = usage
	}
}

extension APIMessage: Decodable {
	private enum Keys: String, CodingKey {
		case id, role, model, content, usage
		case stopReason = "stop_reason"
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: Keys.self)
		id = try? container.decode(String.self, forKey: .id)
		role = (try? container.decode(String.self, forKey: .role)) ?? ""
		model = try? container.decode(String.self, forKey: .model)
		stopReason = try? container.decode(String.self, forKey: .stopReason)
		usage = try? container.decode(Usage.self, forKey: .usage)
		if let text = try? container.decode(String.self, forKey: .content) {
			content = [.text(text)]
		} else {
			content = (try? container.decode([ContentBlock].self, forKey: .content)) ?? []
		}
	}
}

/// Token usage. Every field is optional because synthetic/error messages omit or zero them.
public struct Usage: Sendable, Hashable, Codable {
	public let inputTokens: Int?
	public let outputTokens: Int?
	public let cacheCreationInputTokens: Int?
	public let cacheReadInputTokens: Int?
	/// How `cacheCreationInputTokens` splits by cache lifetime (1-hour writes cost more than 5-minute ones).
	public let cacheCreation: CacheCreation?

	private enum CodingKeys: String, CodingKey {
		case inputTokens = "input_tokens"
		case outputTokens = "output_tokens"
		case cacheCreationInputTokens = "cache_creation_input_tokens"
		case cacheReadInputTokens = "cache_read_input_tokens"
		case cacheCreation = "cache_creation"
	}

	public struct CacheCreation: Sendable, Hashable, Codable {
		public let ephemeral5mInputTokens: Int?
		public let ephemeral1hInputTokens: Int?

		private enum CodingKeys: String, CodingKey {
			case ephemeral5mInputTokens = "ephemeral_5m_input_tokens"
			case ephemeral1hInputTokens = "ephemeral_1h_input_tokens"
		}
	}
}
