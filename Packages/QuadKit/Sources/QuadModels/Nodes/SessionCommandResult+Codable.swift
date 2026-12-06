import Foundation

extension SessionCommandResult: Codable {
	private enum CodingKeys: String, CodingKey {
		case commandID, sessionID, status, reason, detail
	}

	/// Tolerant: the command id is required. Any status but `done` reads as rejected, with its reason (or, without one,
	/// the status itself as the reason).
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		commandID = try container.decode(UUID.self, forKey: .commandID)
		sessionID = (try? container.decode(String.self, forKey: .sessionID)) ?? ""
		let status = (try? container.decode(String.self, forKey: .status)) ?? ""
		if status == "done" {
			outcome = .done
		} else {
			let reason = (try? container.decode(SessionControlReason.self, forKey: .reason)) ?? SessionControlReason(rawValue: status)
			outcome = .rejected(reason, detail: try? container.decode(String.self, forKey: .detail))
		}
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(commandID, forKey: .commandID)
		try container.encode(sessionID, forKey: .sessionID)
		switch outcome {
		case .done:
			try container.encode("done", forKey: .status)
		case .rejected(let reason, let detail):
			try container.encode("rejected", forKey: .status)
			try container.encode(reason, forKey: .reason)
			try container.encodeIfPresent(detail, forKey: .detail)
		}
	}
}
