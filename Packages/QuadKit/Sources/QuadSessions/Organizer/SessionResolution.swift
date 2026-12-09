import Foundation
import QuadModels

/// Why a session still needs something before it's resolved: something runs for it, or it carries its working copy's
/// pending changes (uncommitted changes or unpushed commits; only the newest candidate session in that working copy
/// carries them, see `carriers(of:workingCopy:)`). Archived, hidden and given-up sessions are always resolved.
public struct SessionResolution: Sendable, Hashable {
	/// A turn or background work runs, or the session waits on you mid-turn.
	public var isRunning: Bool
	/// The working copy's pending changes, when this session carries them and something is pending; nil otherwise.
	public var changes: PendingChanges?

	public init(isRunning: Bool = false, changes: PendingChanges? = nil) {
		self.isRunning = isRunning
		self.changes = changes?.isPending == true ? changes : nil
	}

	public static let resolved = SessionResolution()
	/// The SF Symbol of the unresolved mark and the Unresolved collection.
	public static let symbolName = "circle.dashed"

	public var isUnresolved: Bool { isRunning || changes != nil }

	/// "Unresolved: running", "Unresolved: uncommitted changes and 2 unpushed commits", "Unresolved: running, uncommitted
	/// changes"; nil when resolved.
	public var summary: String? {
		var reasons: [String] = []
		if isRunning { reasons.append("running") }
		if let changes = changes?.summary { reasons.append(changes.prefix(1).lowercased() + changes.dropFirst()) }
		return reasons.isEmpty ? nil : "Unresolved: " + reasons.joined(separator: ", ")
	}
}

extension SessionResolution {
	/// The session's resolution. `isGivenUp`: this Mac gave it up to another Mac. `changes` is its working copy's state,
	/// which only counts when `carriesChanges` (it's the newest candidate there).
	public init(_ session: SessionSummary, isGivenUp: Bool, status: SessionProcessStatus, changes: PendingChanges?, carriesChanges: Bool) {
		guard Self.isCandidate(session, isGivenUp: isGivenUp) else {
			self = .resolved
			return
		}
		self.init(isRunning: Self.isRunning(session, status: status), changes: carriesChanges ? changes : nil)
	}

	/// Neither archived in the desktop app, hidden in QuadNode nor given up to another Mac: the only sessions that can be
	/// unresolved, and the only ones that can carry their working copy's changes.
	public static func isCandidate(_ session: SessionSummary, isGivenUp: Bool) -> Bool {
		!session.isArchived && !session.isHidden && !isGivenUp
	}

	/// In flight or background work, or waiting for you while a process has it open and the wait isn't only an
	/// unanswered turn-ending ask (a permission prompt, an approval in QuadNode). The Done flag doesn't matter.
	public static func isRunning(_ session: SessionSummary, status: SessionProcessStatus) -> Bool {
		if status.phase.isWorking { return true }
		guard status.phase == .waitingForYou, status.owner != nil else { return false }
		guard let ask = session.pendingAsk ?? session.remote?.session.pendingAsk else { return true }
		return status.waitingReason != ask
	}
}
