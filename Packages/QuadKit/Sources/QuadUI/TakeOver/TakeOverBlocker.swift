import Foundation
import QuadSessions

/// Why a stored session owned by another app can't be taken over right now (nil from `check` when it can).
/// Taking over needs the conversation guard, so the other app refuses its next prompt instead of forking the transcript.
public enum TakeOverBlocker: Equatable, Sendable {
	/// A QuadNode chat already continues the session.
	case alreadyHere
	/// No other app owns it; Resume continues it.
	case notOwnedElsewhere
	case guardNotInstalled
	case working(app: String)
	case waiting(app: String, reason: String?)
	case backgroundWork(app: String)
	case stalled(app: String)
	/// Idle, but not quiet for long enough yet (`SessionStatusRules.quietPeriod`), or something still runs.
	case settling

	/// Nil when `session` can be taken over: another live app owns it, the guard is installed and `status.canTakeOver`.
	public static func check(session: SessionSummary, status: SessionProcessStatus, isGuardInstalled: Bool, hasChat: Bool) -> TakeOverBlocker? {
		if hasChat || status.owner?.app == .quadNode { return .alreadyHere }
		guard session.isReadOnly, let owner = status.owner ?? status.staleOwner else { return .notOwnedElsewhere }
		if !isGuardInstalled { return .guardNotInstalled }
		if status.canTakeOver { return nil }
		let app = owner.app.displayName
		switch status.phase {
		case .inFlight: return .working(app: app)
		case .waitingForYou: return .waiting(app: app, reason: owner.waitingFor)
		case .backgroundWork: return .backgroundWork(app: app)
		case .stale: return .stalled(app: app)
		case .idle, .inactive: return .settling
		}
	}

	public var message: String {
		switch self {
		case .alreadyHere: "Already open in QuadNode"
		case .notOwnedElsewhere: "No other app has this session open — use Resume"
		case .guardNotInstalled: "Guard not installed — turn it on in Settings"
		case .working(let app): "Session is working in \(app)"
		case .waiting(let app, "permission prompt"): "Waiting for a permission prompt in \(app)"
		case .waiting(let app, "input needed"): "Waiting for an answer in \(app)"
		case .waiting(let app, _): "Waiting for you in \(app)"
		case .backgroundWork(let app): "Background work is still running in \(app)"
		case .stalled(let app): "Session looks stalled in \(app) — stop it there first"
		case .settling: "Just finished — available in a few seconds"
		}
	}
}
