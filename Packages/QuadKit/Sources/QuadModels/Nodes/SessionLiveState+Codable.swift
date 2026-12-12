import Foundation

extension SessionLiveState: Codable {
	private enum CodingKeys: String, CodingKey {
		case ownerNodeID, sessionID, canControl, reason, isTurnRunning, approvals, takeOver, questionTakeOver, move, promptSuggestion, continuedElsewhere
	}

	/// Tolerant: the ids are required. A missing `canControl` reads as false, and then a missing reason as an unknown
	/// one; an approval that can't be decoded is skipped; a missing or unreadable `takeOver`, `questionTakeOver`, `move`,
	/// `promptSuggestion` or `continuedElsewhere` (an older owner) reads as nil.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		ownerNodeID = try container.decode(String.self, forKey: .ownerNodeID)
		sessionID = try container.decode(String.self, forKey: .sessionID)
		let canControl = (try? container.decode(Bool.self, forKey: .canControl)) ?? false
		reason = canControl ? nil : (try? container.decode(SessionControlReason.self, forKey: .reason)) ?? SessionControlReason(rawValue: "")
		isTurnRunning = (try? container.decode(Bool.self, forKey: .isTurnRunning)) ?? false
		approvals = ((try? container.decode([Lossy<Approval>].self, forKey: .approvals)) ?? []).compactMap(\.value)
		takeOver = try? container.decode(SessionTakeOver.self, forKey: .takeOver)
		questionTakeOver = try? container.decode(String.self, forKey: .questionTakeOver)
		move = try? container.decode(SessionTakeOver.self, forKey: .move)
		promptSuggestion = try? container.decode(String.self, forKey: .promptSuggestion)
		continuedElsewhere = try? container.decode(ContinuedElsewhere.self, forKey: .continuedElsewhere)
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(ownerNodeID, forKey: .ownerNodeID)
		try container.encode(sessionID, forKey: .sessionID)
		try container.encode(canControl, forKey: .canControl)
		try container.encodeIfPresent(reason, forKey: .reason)
		try container.encode(isTurnRunning, forKey: .isTurnRunning)
		try container.encode(approvals, forKey: .approvals)
		try container.encodeIfPresent(takeOver, forKey: .takeOver)
		try container.encodeIfPresent(questionTakeOver, forKey: .questionTakeOver)
		try container.encodeIfPresent(move, forKey: .move)
		try container.encodeIfPresent(promptSuggestion, forKey: .promptSuggestion)
		try container.encodeIfPresent(continuedElsewhere, forKey: .continuedElsewhere)
	}
}

extension SessionLiveState.Approval: Codable {
	private enum CodingKeys: String, CodingKey {
		case requestID, request
	}

	/// The request travels as the CLI sent it (`PermissionRequest.raw`) and is decoded the same way.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		requestID = try container.decode(String.self, forKey: .requestID)
		request = try container.decode(PermissionRequest.self, forKey: .request)
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(requestID, forKey: .requestID)
		try container.encode(request.raw, forKey: .request)
	}
}
