import Foundation
import QuadModels

/// A session this node hosts that other nodes may control (the app's hosted session), as `NodeLink` sees it. Reading
/// these properties inside an observation tracks them, so the live state follows them (`NodeLink+LiveState.swift`).
@MainActor public protocol ControllableSession: AnyObject {
	var isProcessRunning: Bool { get }
	var isTurnRunning: Bool { get }
	/// The permission requests waiting, oldest first; only the first may be answered.
	var controlApprovals: [SessionLiveState.Approval] { get }
	/// The CLI's suggested next prompt, until the next prompt is sent.
	var promptSuggestion: String? { get }
	/// Sends `text` as a prompt without touching the local composer; false when a send is already in progress.
	func sendPrompt(_ text: String) -> Bool
	/// Answers the first pending request when its id is `requestID`; false otherwise.
	func answerApproval(_ requestID: String, with decision: PermissionDecision) -> Bool
	func interruptTurn()
}

/// A command this node sent to a session's owner, and where it stands (`NodeLink.sentCommands`).
public struct SentCommand: Sendable, Hashable {
	public enum Status: Sendable, Hashable {
		case sending
		case done
		case rejected(SessionControlReason, detail: String?)
		/// The owner hasn't answered within `FollowSettings.commandTimeout`; a later answer still settles it.
		case noAnswer
		/// The owner couldn't be reached, so nothing was sent.
		case unreachable
	}

	public var key: TranscriptFollowKey
	public var status: Status

	public init(key: TranscriptFollowKey, status: Status) {
		self.key = key
		self.status = status
	}
}

/// The owner's control bookkeeping (`NodeLink.control`): the live state each follower was sent last, the watch that
/// follows the hosted sessions, the queue that keeps live-state sends in order, the results of recent commands by
/// id (at most `resultLimit`, oldest dropped first) so a repeat is answered again without running twice, and the
/// takeovers and reloads under way (the command running each, by session id; one per session at a time).
struct OwnerControl {
	static let resultLimit = 256

	var liveStatesSent: [ServedFollow.Key: SessionLiveState] = [:]
	var watch: Task<Void, Never>?
	var sends: Task<Void, Never>?
	var takingOver: [String: UUID] = [:]
	private(set) var results: [UUID: SessionCommandResult] = [:]
	private var resultOrder: [UUID] = []

	mutating func remember(_ result: SessionCommandResult) {
		guard results.updateValue(result, forKey: result.commandID) == nil else { return }
		resultOrder.append(result.commandID)
		if resultOrder.count > Self.resultLimit { results[resultOrder.removeFirst()] = nil }
	}
}
