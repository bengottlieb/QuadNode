import Foundation

/// What QuadNode knows about a session beyond its summary (the UI fills it; `.idle` when there's nothing).
public struct SessionActivity: Sendable, Hashable {
	/// A turn is running in a hosted session.
	public var isBusy: Bool
	/// The hosted session waits on the user: a pending approval or a prompt a hook (e.g. the session guard) blocked.
	public var needsAttention: Bool
	/// The session's phase from `SessionStatusMonitor` (or QuadNode's hosted sessions). When set it decides the column;
	/// otherwise the phase is worked out from the summary and the two flags above (`SessionPhase.init(_:activity:now:)`).
	public var phase: SessionPhase?

	public init(isBusy: Bool = false, needsAttention: Bool = false, phase: SessionPhase? = nil) {
		self.isBusy = isBusy
		self.needsAttention = needsAttention
		self.phase = phase
	}

	public static let idle = SessionActivity()
}

/// A session's column on the status board. Done wins; otherwise the session's phase decides: waiting for you is
/// Needs You, in flight or background work is Running, anything else (idle, not running, stalled) is Paused.
/// A session also needs you when its agent ended a turn with an unanswered ask (`SessionSummary.pendingAsk`),
/// nothing is running it, and it was modified within `SessionBoard.activeWindow`.
/// Unresolved is the board's own lane (`SessionBoard`): a would-be Paused session that's unresolved
/// (`SessionResolution`); the initialisers never produce it, so everywhere else such a session is Paused.
public enum SessionBoardStatus: String, Sendable, Hashable, CaseIterable, Identifiable {
	case needsYou, running, unresolved, paused, done

	public init(_ summary: SessionSummary, metadata: SessionMetadata, activity: SessionActivity, now: Date = .now) {
		if metadata.isDone {
			self = .done
		} else {
			self = Self(phase: activity.phase ?? SessionPhase(summary, activity: activity, now: now))
		}
	}

	public init(phase: SessionPhase) {
		switch phase {
		case .waitingForYou: self = .needsYou
		case .inFlight, .backgroundWork: self = .running
		case .idle, .inactive, .stale: self = .paused
		}
	}

	public var id: String { rawValue }

	public var displayName: String {
		switch self {
		case .needsYou: "Needs You"
		case .running: "Running"
		case .unresolved: "Unresolved"
		case .paused: "Paused"
		case .done: "Done"
		}
	}

	public var symbolName: String {
		switch self {
		case .needsYou: "exclamationmark.bubble"
		case .running: "play.circle"
		case .unresolved: SessionResolution.symbolName
		case .paused: "pause.circle"
		case .done: "checkmark.circle"
		}
	}
}
