import Foundation

extension SessionCommand: Codable {
	private enum CodingKeys: String, CodingKey {
		case id, senderNodeID, ownerNodeID, sessionID, sentAt, kind, text, requestID, decision, answering
	}

	/// Tolerant: the id and the three node and session ids are required. A missing date reads as the distant past (so
	/// the owner rejects it as expired); a missing, unknown or unreadable kind reads as `.unknown`.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		id = try container.decode(UUID.self, forKey: .id)
		senderNodeID = try container.decode(String.self, forKey: .senderNodeID)
		ownerNodeID = try container.decode(String.self, forKey: .ownerNodeID)
		sessionID = try container.decode(String.self, forKey: .sessionID)
		sentAt = (try? container.decode(Date.self, forKey: .sentAt)) ?? .distantPast
		let name = (try? container.decode(String.self, forKey: .kind)) ?? ""
		switch name {
		case "prompt":
			kind = .prompt(text: (try? container.decode(String.self, forKey: .text)) ?? "")
		case "interrupt":
			kind = .interrupt
		case "takeOverPrompt":
			kind = .takeOverPrompt(text: (try? container.decode(String.self, forKey: .text)) ?? "", answering: try? container.decode(String.self, forKey: .answering))
		case "takeOver":
			kind = .takeOver
		case "reload":
			kind = .reload
		case "decision":
			if let requestID = try? container.decode(String.self, forKey: .requestID), let decision = (try? container.decode(WireDecision.self, forKey: .decision))?.decision {
				kind = .decision(requestID: requestID, decision: decision)
			} else {
				kind = .unknown(name)
			}
		default:
			kind = .unknown(name)
		}
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(id, forKey: .id)
		try container.encode(senderNodeID, forKey: .senderNodeID)
		try container.encode(ownerNodeID, forKey: .ownerNodeID)
		try container.encode(sessionID, forKey: .sessionID)
		try container.encode(sentAt, forKey: .sentAt)
		switch kind {
		case .prompt(let text):
			try container.encode("prompt", forKey: .kind)
			try container.encode(text, forKey: .text)
		case .decision(let requestID, let decision):
			try container.encode("decision", forKey: .kind)
			try container.encode(requestID, forKey: .requestID)
			try container.encode(WireDecision(decision), forKey: .decision)
		case .interrupt:
			try container.encode("interrupt", forKey: .kind)
		case .takeOverPrompt(let text, let answering):
			try container.encode("takeOverPrompt", forKey: .kind)
			try container.encode(text, forKey: .text)
			try container.encodeIfPresent(answering, forKey: .answering)
		case .takeOver:
			try container.encode("takeOver", forKey: .kind)
		case .reload:
			try container.encode("reload", forKey: .kind)
		case .unknown(let name):
			try container.encode(name, forKey: .kind)
		}
	}
}

/// A permission decision on the wire: `behavior` (`allow`, `deny`), a deny's `message` and `interrupt`, and an allow's
/// `updatedPermissions` (which the owner refuses). An allow's input doesn't travel.
private struct WireDecision: Codable {
	var behavior: String
	var message: String?
	var interrupt: Bool?
	var updatedPermissions: [JSONValue]?

	init(_ decision: PermissionDecision) {
		switch decision {
		case .allow(_, let rules):
			behavior = "allow"
			updatedPermissions = rules.isEmpty ? nil : rules
		case .deny(let message, let interrupt):
			behavior = "deny"
			self.message = message
			self.interrupt = interrupt ? true : nil
		}
	}

	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		behavior = (try? container.decode(String.self, forKey: .behavior)) ?? ""
		message = try? container.decode(String.self, forKey: .message)
		interrupt = try? container.decode(Bool.self, forKey: .interrupt)
		updatedPermissions = try? container.decode([JSONValue].self, forKey: .updatedPermissions)
	}

	/// Nil for a behavior this version doesn't know.
	var decision: PermissionDecision? {
		switch behavior {
		case "allow": .allow(updatedInput: nil, updatedPermissions: updatedPermissions ?? [])
		case "deny": .deny(message: message ?? "", interrupt: interrupt ?? false)
		default: nil
		}
	}
}
