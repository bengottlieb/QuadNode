import Foundation

/// A command from a node following a session to the node that owns it (docs/protocol.md §7): a prompt, an answer to
/// a pending permission request, an interrupt, a prompt that first continues the session in QuadNode there, that
/// continuation alone, or catching a hosted session up after another app continued it. The owner runs it at most once (by `id`) and only shortly after `sentAt`, and answers with a
/// `SessionCommandResult`.
public struct SessionCommand: Sendable, Hashable {
	public enum Kind: Sendable, Hashable {
		case prompt(text: String)
		/// The answer to the pending request `requestID`. Only allow once and deny are accepted from another node; an
		/// allow always runs the input as the owner holds it (the follower's copy may be shortened), so none travels.
		case decision(requestID: String, decision: PermissionDecision)
		case interrupt
		/// For a session another app has open on the owner: continue it in QuadNode there (as Continue in QuadNode does
		/// locally), then send `text` as a prompt. Sent to a hosted session it's a plain prompt. An owner that predates
		/// it reads it as `.unknown` and rejects it. `answering` (key `answering`, left out when nil) is the tool_use id of
		/// the AskUserQuestion call `text` answers: the owner may then take over a session whose app waits on that very
		/// question (`SessionLiveState.questionTakeOver`); an owner that predates it ignores it and refuses as before.
		case takeOverPrompt(text: String, answering: String? = nil)
		/// For a session another app has open on the owner: continue it in QuadNode there, as `takeOverPrompt` does under
		/// the same rules (but never the question exception), and send nothing; the follower then controls the hosted
		/// session as usual. Sent to a hosted session it's already done. An owner that predates it reads it as `.unknown`
		/// and rejects it (`notHosted` for a session it doesn't host).
		case takeOver
		/// For a hosted session whose last prompt the session guard refused because another app continued it
		/// (`SessionLiveState.continuedElsewhere`): restart it on its saved transcript, as Reload does on the owner, and
		/// send nothing. An owner that predates it reads it as `.unknown` and rejects it.
		case reload
		/// A kind this version doesn't know (its raw name), or one that couldn't be read; the owner rejects it.
		case unknown(String)
	}

	public var id: UUID
	public var senderNodeID: String
	public var ownerNodeID: String
	/// The owner's session id (`NodeSession.id`).
	public var sessionID: String
	public var sentAt: Date
	public var kind: Kind

	public init(id: UUID = UUID(), senderNodeID: String, ownerNodeID: String, sessionID: String, sentAt: Date = .now, kind: Kind) {
		self.id = id
		self.senderNodeID = senderNodeID
		self.ownerNodeID = ownerNodeID
		self.sessionID = sessionID
		self.sentAt = sentAt
		self.kind = kind
	}

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> SessionCommand {
		try NodeSnapshot.decoder().decode(SessionCommand.self, from: data)
	}
}

/// The owner's answer to a `SessionCommand`: done, or rejected with a reason (and maybe a detail).
public struct SessionCommandResult: Sendable, Hashable {
	public enum Outcome: Sendable, Hashable {
		case done
		case rejected(SessionControlReason, detail: String? = nil)
	}

	public var commandID: UUID
	public var sessionID: String
	public var outcome: Outcome

	public init(commandID: UUID, sessionID: String, outcome: Outcome) {
		self.commandID = commandID
		self.sessionID = sessionID
		self.outcome = outcome
	}

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> SessionCommandResult {
		try NodeSnapshot.decoder().decode(SessionCommandResult.self, from: data)
	}
}
