import Foundation
import QuadSessions

/// Why a stored session another app has open can't be continued in QuadNode right now (nil from `check` when it can).
/// Opening it here alongside the other app needs the session guard installed and loaded by the owning process, so the other app refuses its
/// next prompt instead of forking the transcript.
public enum TakeOverBlocker: Equatable, Sendable {
	/// A hosted session already continues the session.
	case alreadyHere
	case historyOnly
	/// The session is on another Mac (`SessionSummary.remote`).
	case onAnotherMac
	/// No other app owns it; Resume Here continues it.
	case notOwnedElsewhere
	case guardNotInstalled
	/// The guard has no record for the owner yet (e.g. it started before the guard was installed): hooks load mid-life,
	/// but its next prompt would start from the transcript as it is then, so it wouldn't refuse it (docs/protocol.md §4).
	case ownerNotGuarded(app: String)
	case working(app: String)
	case waiting(app: String, reason: String?)
	case backgroundWork(app: String)
	case stalled(app: String)
	/// Idle, but not quiet for long enough yet (`SessionStatusRules.quietPeriod`), or something still runs.
	case settling

	/// Nil when `session` can be continued here: another live app owns it, the guard is installed and active in the owner,
	/// and `status.canTakeOver`. Checked in that order.
	public static func check(session: SessionSummary, status: SessionProcessStatus, isGuardInstalled: Bool, hasHostedSession: Bool) -> TakeOverBlocker? {
		switch session.provider {
		case .claude: break
		case .codex: return .historyOnly
		case .remote: return .onAnotherMac
		}
		if hasHostedSession || status.owner?.app == .quadNode || status.otherOwners.contains(where: { $0.app == .quadNode }) { return .alreadyHere }
		guard session.isReadOnly, let owner = status.owner ?? status.staleOwner else { return .notOwnedElsewhere }
		if !isGuardInstalled { return .guardNotInstalled }
		let app = owner.app.displayName
		if let unguarded = ([owner] + status.otherOwners).first(where: { $0.isGuarded != true }) {
			return .ownerNotGuarded(app: unguarded.app.displayName)
		}
		if status.canTakeOver { return nil }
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
		case .historyOnly: "OpenAI session history is read-only"
		case .onAnotherMac: "This session is on another Mac"
		case .alreadyHere: "Already open in QuadNode"
		case .notOwnedElsewhere: "No other app has this session open — use Resume Here"
		case .guardNotInstalled: "Guard not installed — turn it on in Settings"
		case .ownerNotGuarded(let app): "Guard not active in \(app) yet — it starts with the next prompt there"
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
