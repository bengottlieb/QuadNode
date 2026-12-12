import Foundation

/// What a node following a session needs to control it, sent by the node that owns the session (docs/protocol.md §7):
/// whether it can be controlled from another node and, if not, why; whether a turn is running; and the permission
/// requests waiting, in order (only while it can be controlled); for a session another app has open there, whether
/// a prompt from another node may continue it in QuadNode (`takeOver`); and whether another app has continued the hosted
/// session since (`continuedElsewhere`).
public struct SessionLiveState: Sendable, Hashable {
	/// One pending `can_use_tool` request: its control request id and the request, enough to draw the approval card.
	public struct Approval: Sendable, Hashable {
		public var requestID: String
		public var request: PermissionRequest

		public init(requestID: String, request: PermissionRequest) {
			self.requestID = requestID
			self.request = request
		}
	}

	public var ownerNodeID: String
	/// The owner's session id (`NodeSession.id`).
	public var sessionID: String
	/// Why it can't be controlled from another node; nil when it can.
	public var reason: SessionControlReason?
	public var isTurnRunning: Bool
	public var approvals: [Approval]
	/// Only while the session isn't hosted in QuadNode there (`reason` is `notHosted`): whether a `takeOverPrompt`
	/// or a prompt-less `takeOver` would be run (the same rules), or why not. Nil when it doesn't apply, or from an owner that predates it.
	public var takeOver: SessionTakeOver?
	/// Only while `takeOver` is blocked because the app that has the session open waits on an AskUserQuestion: that
	/// call's tool_use id, when a `takeOverPrompt` answering it (`answering`) would be run anyway. Nil otherwise, or from
	/// an owner that predates it.
	public var questionTakeOver: String?
	/// Whether the follower may move the session to itself now (`SessionMove`), or why not. Nil from an owner that
	/// predates moving (the follower offers no move).
	public var move: SessionTakeOver?
	/// The CLI's suggested next prompt, only while the session can be controlled and no turn runs (the follower's
	/// composer placeholder). Nil when there is none, or from an owner that predates it.
	public var promptSuggestion: String?
	/// Only while the session can be controlled: its last prompt was refused because another app continued it, until a
	/// `reload` (or a local Reload) catches it up. Nil otherwise, or from an owner that predates it.
	public var continuedElsewhere: ContinuedElsewhere?

	public init(ownerNodeID: String, sessionID: String, reason: SessionControlReason?, isTurnRunning: Bool = false, approvals: [Approval] = [], takeOver: SessionTakeOver? = nil, questionTakeOver: String? = nil, move: SessionTakeOver? = nil, promptSuggestion: String? = nil, continuedElsewhere: ContinuedElsewhere? = nil) {
		self.ownerNodeID = ownerNodeID
		self.sessionID = sessionID
		self.reason = reason
		self.isTurnRunning = isTurnRunning
		self.approvals = approvals
		self.takeOver = takeOver
		self.questionTakeOver = questionTakeOver
		self.move = move
		self.promptSuggestion = promptSuggestion
		self.continuedElsewhere = continuedElsewhere
	}

	public var canControl: Bool { reason == nil }

	public func encoded() throws -> Data {
		try NodeSnapshot.encoder().encode(self)
	}

	public static func decode(_ data: Data) throws -> SessionLiveState {
		try NodeSnapshot.decoder().decode(SessionLiveState.self, from: data)
	}

	/// The same state with every string in the approvals' requests longer than `limit` UTF-8 bytes cut, as oversized
	/// transcript lines are (`TranscriptLine.fitted`); the requests keep their structure and still decode. A suggestion
	/// that long is dropped, and so is a refused prompt's text.
	public func truncatingStrings(longerThan limit: Int) -> SessionLiveState {
		var state = self
		state.approvals = approvals.map { approval in
			let request = (try? Approval.request(from: approval.request.raw.truncatingStrings(longerThan: limit))) ?? approval.request
			return Approval(requestID: approval.requestID, request: request)
		}
		if let promptSuggestion, promptSuggestion.utf8.count > limit { state.promptSuggestion = nil }
		if let prompt = continuedElsewhere?.prompt, prompt.utf8.count > limit { state.continuedElsewhere?.prompt = "" }
		return state
	}
}

extension SessionLiveState.Approval {
	/// A permission request from its raw JSON (`PermissionRequest.raw`).
	static func request(from raw: JSONValue) throws -> PermissionRequest {
		try JSONDecoder().decode(PermissionRequest.self, from: JSONEncoder().encode(raw))
	}
}
