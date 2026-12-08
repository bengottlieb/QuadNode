import Foundation

extension SessionMove: Codable {
	private enum CodingKeys: String, CodingKey {
		case moveID, senderNodeID, recipientNodeID, sessionID, sentAt, step, existingSize, offer, existing, offset, sha256, reason
	}

	/// Tolerant: the move id and the three node and session ids are required. A missing date reads as the distant past;
	/// a missing or unknown step, or one whose required value can't be read (`offer`, `ack`, `received`), reads as
	/// `.unknown`. Optional values (`existingSize`, `existing`) that can't be read are nil; a missing abort reason is empty.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		moveID = try container.decode(UUID.self, forKey: .moveID)
		senderNodeID = try container.decode(String.self, forKey: .senderNodeID)
		recipientNodeID = try container.decode(String.self, forKey: .recipientNodeID)
		sessionID = try container.decode(String.self, forKey: .sessionID)
		sentAt = (try? container.decode(Date.self, forKey: .sentAt)) ?? .distantPast
		let name = (try? container.decode(String.self, forKey: .step)) ?? ""
		func value<T: Decodable>(_ key: CodingKeys) -> T? { try? container.decode(T.self, forKey: key) }
		switch name {
		case "prepare": step = .prepare(existingSize: value(.existingSize))
		case "offer": step = value(.offer).map { .offer($0) } ?? .unknown(name)
		case "start": step = .start(existing: value(.existing))
		case "ack": step = value(.offset).map { .ack(offset: $0) } ?? .unknown(name)
		case "received": step = value(.sha256).map { .received(sha256: $0) } ?? .unknown(name)
		case "commit": step = .commit
		case "installed": step = .installed
		case "abort": step = .abort(reason: value(.reason) ?? "")
		default: step = .unknown(name)
		}
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(moveID, forKey: .moveID)
		try container.encode(senderNodeID, forKey: .senderNodeID)
		try container.encode(recipientNodeID, forKey: .recipientNodeID)
		try container.encode(sessionID, forKey: .sessionID)
		try container.encode(sentAt, forKey: .sentAt)
		try container.encode(step.name, forKey: .step)
		switch step {
		case .prepare(let existingSize): try container.encodeIfPresent(existingSize, forKey: .existingSize)
		case .offer(let offer): try container.encode(offer, forKey: .offer)
		case .start(let existing): try container.encodeIfPresent(existing, forKey: .existing)
		case .ack(let offset): try container.encode(offset, forKey: .offset)
		case .received(let sha256): try container.encode(sha256, forKey: .sha256)
		case .abort(let reason): try container.encode(reason, forKey: .reason)
		case .commit, .installed, .unknown: break
		}
	}
}

extension SessionMove.Step {
	/// The step's name on the wire.
	public var name: String {
		switch self {
		case .prepare: "prepare"
		case .offer: "offer"
		case .start: "start"
		case .ack: "ack"
		case .received: "received"
		case .commit: "commit"
		case .installed: "installed"
		case .abort: "abort"
		case .unknown(let name): name
		}
	}
}
