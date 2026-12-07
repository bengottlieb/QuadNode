import Foundation

/// One displayable row of a transcript, independent of whether it came from disk or a live stream.
public struct TranscriptItem: Sendable, Hashable, Identifiable {
	/// Stable per item: `<entry uuid>#<block index>`, or the tool_use id for tool calls.
	public let id: String
	public let date: Date?
	public let kind: Kind
	/// Set when the item belongs to a subagent (sidechain / non-nil parent_tool_use_id).
	public let isSidechain: Bool

	public enum Kind: Sendable, Hashable {
		case userText(String)
		/// A prompt the user sent while a turn ran, absorbed into that turn (`queued_command` attachment).
		case queuedPrompt(String)
		/// A prompt with images: only images, or the prompt's text (`PromptImage.text`) with them.
		case userImage(PromptImage)
		/// User content that isn't a typed prompt (slash/shell commands, notifications, host notes).
		case event(TranscriptEvent)
		case assistantText(String)
		/// Empty text means the thinking was redacted (the usual case on disk).
		case thinking(String)
		case toolUse(ToolUse)
		case toolResult(ToolResult)
		case systemNotice(String)
		/// The summary the CLI writes after compacting (`isCompactSummary` user entry); not typed by the user.
		case compactSummary(String)
	}

	public init(id: String, date: Date? = nil, kind: Kind, isSidechain: Bool = false) {
		self.id = id
		self.date = date
		self.kind = kind
		self.isSidechain = isSidechain
	}
}

public struct ToolUse: Sendable, Hashable {
	public let id: String
	public let name: String
	public let input: JSONValue
	public let payload: ToolPayload

	public init(id: String, name: String, input: JSONValue) {
		self.id = id
		self.name = name
		self.input = input
		self.payload = ToolPayload(toolName: name, input: input)
	}
}

public struct ToolResult: Sendable, Hashable {
	public let toolUseId: String
	public let isError: Bool
	/// Text content of the result (images omitted).
	public let text: String
	/// Structured tool output (`toolUseResult` / `tool_use_result`), when present.
	public let structured: JSONValue?
	/// Images in the result (screenshots); nil for one that can't be shown (see `ToolResultBlock.images`).
	public let images: [InlineImage?]

	public init(toolUseId: String, isError: Bool, text: String, structured: JSONValue? = nil, images: [InlineImage?] = []) {
		self.toolUseId = toolUseId
		self.isError = isError
		self.text = text
		self.structured = structured
		self.images = images
	}
}

public extension TranscriptItem {
	/// Items for each content block of a message. `idPrefix` should be the entry/message uuid.
	/// User text is classified by `UserText.parse` (`isHostSynthetic`: the entry's `turnOrigin` is `host_synthetic`).
	/// A user message's images go with its first prompt text (one `userImage` item), or stand alone at the first image
	/// when it has no text; with text that isn't a prompt (events, hidden), they're left out.
	static func items(from message: APIMessage, idPrefix: String, date: Date? = nil, isSidechain: Bool = false, toolUseResult: JSONValue? = nil, isHostSynthetic: Bool = false) -> [TranscriptItem] {
		let isUser = message.role == "user"
		let imageBlocks: [JSONValue] = isUser ? message.content.compactMap { if case .image(let raw) = $0 { raw } else { nil } } : []
		let firstImage = PromptImage.isImagesOnly(message.content) ? message.content.firstIndex { if case .image = $0 { true } else { false } } : nil
		var items: [TranscriptItem] = message.content.enumerated().compactMap { index, block in
			let id = "\(idPrefix)#\(index)"
			let kind: Kind? = switch block {
			case .text(let text) where isUser: userKind(UserText.parse(text, isHostSynthetic: isHostSynthetic))
			case .text(let text): .assistantText(text)
			case .image where index == firstImage: .userImage(PromptImage(blocks: imageBlocks))
			case .thinking(let text, _): .thinking(text)
			case .redactedThinking: .thinking("")
			case .toolUse(let use): .toolUse(ToolUse(id: use.id, name: use.name, input: use.input))
			case .toolResult(let result): .toolResult(ToolResult(toolUseId: result.toolUseId, isError: result.isError, text: result.text, structured: toolUseResult, images: result.images))
			case .image, .unknown: nil
			}
			return kind.map { TranscriptItem(id: id, date: date, kind: $0, isSidechain: isSidechain) }
		}
		if firstImage == nil, !imageBlocks.isEmpty, let index = items.firstIndex(where: { if case .userText = $0.kind { true } else { false } }), case .userText(let prompt) = items[index].kind {
			items[index] = TranscriptItem(id: items[index].id, date: date, kind: .userImage(PromptImage(blocks: imageBlocks, text: prompt)), isSidechain: isSidechain)
		}
		return items
	}

	private static func userKind(_ text: UserText) -> Kind? {
		switch text {
		case .prompt(let prompt): .userText(prompt)
		case .event(let event): .event(event)
		case .hidden: nil
		}
	}
}
