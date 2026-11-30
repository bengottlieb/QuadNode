import Foundation

/// The JSON the CLI writes to a command hook's stdin (verified on 2.1.332). Every field is optional
/// here: anything missing or malformed makes the guard allow.
public struct HookInput: Sendable, Hashable, Decodable {
	public var sessionId: String?
	public var transcriptPath: String?
	public var hookEventName: String?
	/// SessionStart: `startup`, `resume`, `clear` or `compact`.
	public var source: String?
	/// UserPromptSubmit: the prompt text.
	public var prompt: String?
	/// UserPromptSubmit (and Stop): the id the CLI writes as `promptId` on this prompt's user entry.
	public var promptId: String?

	private enum CodingKeys: String, CodingKey {
		case sessionId = "session_id", transcriptPath = "transcript_path", hookEventName = "hook_event_name"
		case source, prompt, promptId = "prompt_id"
	}

	public init(sessionId: String? = nil, transcriptPath: String? = nil, hookEventName: String? = nil, source: String? = nil, prompt: String? = nil, promptId: String? = nil) {
		self.sessionId = sessionId
		self.transcriptPath = transcriptPath
		self.hookEventName = hookEventName
		self.source = source
		self.prompt = prompt
		self.promptId = promptId
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		sessionId = try? container.decode(String.self, forKey: .sessionId)
		transcriptPath = try? container.decode(String.self, forKey: .transcriptPath)
		hookEventName = try? container.decode(String.self, forKey: .hookEventName)
		source = try? container.decode(String.self, forKey: .source)
		prompt = try? container.decode(String.self, forKey: .prompt)
		promptId = try? container.decode(String.self, forKey: .promptId)
	}

	/// Nil unless `data` is a JSON object.
	public static func decode(_ data: Data) -> HookInput? {
		try? JSONDecoder().decode(HookInput.self, from: data)
	}
}
