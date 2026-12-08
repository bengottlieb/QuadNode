import Foundation

/// The box an agent in the desktop app ends a turn with: a `mcp__ccd_turn__wrap_up` call (docs/protocol.md §1,
/// "Turn-ending asks"). What was done (`recap`) and, when the turn waits on the user, the question and the choices offered.
public struct WrapUp: Sendable, Hashable {
	public static let toolSuffix = "ccd_turn__wrap_up"

	public let recap: String?
	public let ask: String?
	/// The choices' labels; the user's answer is the next typed prompt (often one of these).
	public let actions: [String]

	/// Nil unless `toolName` is the wrap_up tool and its input has a recap or a question.
	public init?(toolName: String, input: JSONValue) {
		guard toolName.hasSuffix(Self.toolSuffix) else { return nil }
		recap = Self.trimmed(input["recap"])
		ask = Self.trimmed(input["ask"])
		actions = (input["actions"]?.arrayValue ?? []).compactMap { Self.trimmed($0["label"]) }
		guard recap != nil || ask != nil else { return nil }
	}

	private static func trimmed(_ value: JSONValue?) -> String? {
		let text = value?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
		return text?.isEmpty == false ? text : nil
	}
}
