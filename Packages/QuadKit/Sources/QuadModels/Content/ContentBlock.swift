import Foundation

/// One block of `message.content`, shared by on-disk transcripts and stream-json.
public enum ContentBlock: Sendable, Hashable {
	case text(String)
	/// Thinking text is usually empty on disk (redacted); the signature is always present.
	case thinking(text: String, signature: String?)
	case redactedThinking(data: String)
	case toolUse(ToolUseBlock)
	case toolResult(ToolResultBlock)
	case image(JSONValue)
	case unknown(type: String, raw: JSONValue)
}

public struct ToolUseBlock: Sendable, Hashable, Codable {
	public let id: String
	public let name: String
	public let input: JSONValue

	public init(id: String, name: String, input: JSONValue) {
		self.id = id
		self.name = name
		self.input = input
	}
}

public struct ToolResultBlock: Sendable, Hashable {
	public let toolUseId: String
	/// The tool output: a plain string, or an array of text/image blocks.
	public let content: JSONValue
	public let isError: Bool

	public init(toolUseId: String, content: JSONValue, isError: Bool) {
		self.toolUseId = toolUseId
		self.content = content
		self.isError = isError
	}

	/// All text in the result, joined; images are omitted.
	public var text: String {
		switch content {
		case .string(let string): string
		case .array(let blocks): blocks.compactMap { $0["text"]?.stringValue }.joined(separator: "\n")
		default: ""
		}
	}

	/// The result's images (e.g. a screenshot) in order; nil for one that isn't inline or is too large or invalid.
	public var images: [InlineImage?] {
		guard case .array(let blocks) = content else { return [] }
		return blocks.filter { $0["type"]?.stringValue == "image" }.map { InlineImage(block: $0) }
	}
}

extension ContentBlock: Decodable {
	private enum Keys: String, CodingKey {
		case type, text, thinking, signature, data, id, name, input, content
		case toolUseId = "tool_use_id", isError = "is_error"
	}

	public init(from decoder: Decoder) throws {
		let raw = decoder.rawJSON()
		let container = try decoder.container(keyedBy: Keys.self)
		let type = (try? container.decode(String.self, forKey: .type)) ?? ""
		switch type {
		case "text":
			self = .text((try? container.decode(String.self, forKey: .text)) ?? "")
		case "thinking":
			let text = (try? container.decode(String.self, forKey: .thinking)) ?? ""
			self = .thinking(text: text, signature: try? container.decode(String.self, forKey: .signature))
		case "redacted_thinking":
			self = .redactedThinking(data: (try? container.decode(String.self, forKey: .data)) ?? "")
		case "tool_use", "server_tool_use", "mcp_tool_use":
			guard let id = try? container.decode(String.self, forKey: .id), let name = try? container.decode(String.self, forKey: .name) else {
				self = .unknown(type: type, raw: raw)
				return
			}
			let input = (try? container.decode(JSONValue.self, forKey: .input)) ?? .object([:])
			self = .toolUse(ToolUseBlock(id: id, name: name, input: input))
		case "tool_result":
			let id = (try? container.decode(String.self, forKey: .toolUseId)) ?? ""
			let content = (try? container.decode(JSONValue.self, forKey: .content)) ?? .null
			let isError = (try? container.decode(Bool.self, forKey: .isError)) ?? false
			self = .toolResult(ToolResultBlock(toolUseId: id, content: content, isError: isError))
		case "image":
			self = .image(raw)
		default:
			self = .unknown(type: type, raw: raw)
		}
	}
}
