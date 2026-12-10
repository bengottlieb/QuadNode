import Foundation
import QuadModels

/// Why a session still needs something before it's resolved: something runs for it, or it carries its working copy's
/// pending changes (uncommitted changes or unpushed commits; only the newest candidate session in that working copy
/// carries them, see `carriers(of:workingCopy:)`). Archived, hidden and given-up sessions are always resolved.
public struct SessionResolution: Sendable, Hashable {
	/// What runs for it: a turn, background work, or a wait on you mid-turn; nil when nothing does.
	public var activity: Activity?
	/// The working copy's pending changes, when this session carries them and something is pending; nil otherwise.
	public var changes: PendingChanges?

	public init(activity: Activity? = nil, changes: PendingChanges? = nil) {
		self.activity = activity
		self.changes = changes?.isPending == true ? changes : nil
	}

	/// `isRunning` true counts as a running turn.
	public init(isRunning: Bool, changes: PendingChanges? = nil) {
		self.init(activity: isRunning ? .turn : nil, changes: changes)
	}

	/// A turn or background work runs, or the session waits on you mid-turn.
	public var isRunning: Bool { activity != nil }

	public static let resolved = SessionResolution()
	/// The SF Symbol of the unresolved mark and the Unresolved collection.
	public static let symbolName = "circle.dashed"

	public var isUnresolved: Bool { isRunning || changes != nil }

	/// "Unresolved: still running", "Unresolved: uncommitted changes and 2 unpushed commits", "Unresolved: still running,
	/// uncommitted changes"; nil when resolved. `reason(in:)` with no project.
	public var summary: String? { reason(in: nil) }
}

extension SessionResolution {
	/// The session's resolution. `isGivenUp`: this Mac gave it up to another Mac. `changes` is its working copy's state,
	/// which only counts when `carriesChanges` (it's the newest candidate there).
	public init(_ session: SessionSummary, isGivenUp: Bool, status: SessionProcessStatus, changes: PendingChanges?, carriesChanges: Bool) {
		guard Self.isCandidate(session, isGivenUp: isGivenUp) else {
			self = .resolved
			return
		}
		self.init(activity: Self.activity(session, status: status), changes: carriesChanges ? changes : nil)
	}

	/// Neither archived in the desktop app, hidden in QuadNode nor given up to another Mac: the only sessions that can be
	/// unresolved, and the only ones that can carry their working copy's changes.
	public static func isCandidate(_ session: SessionSummary, isGivenUp: Bool) -> Bool {
		!session.isArchived && !session.isHidden && !isGivenUp
	}
}
