import Foundation

/// What a session's process is doing, at a glance (docs/protocol.md, "Session status signals").
public enum SessionPhase: String, Sendable, Hashable, CaseIterable {
	/// No live process owns the session.
	case inactive
	/// A live process owns it and is between turns, with nothing running in the background.
	case idle
	/// A turn is running: the model is requesting/thinking/writing, or a tool or subagent is running.
	case inFlight
	/// Between turns, but background work (a background shell, a background agent) still runs; its
	/// completion notification will start another turn.
	case backgroundWork
	/// Waits on the user: a permission prompt or question in the owning app, a QuadNode approval or refused prompt,
	/// or an unanswered turn-ending ask.
	case waitingForYou
	/// A registry record whose process is gone, or a busy process with no sign of life for `SessionStatusRules.stalledAfter`.
	case stale

	public var displayName: String {
		switch self {
		case .inactive: "Not running"
		case .idle: "Idle"
		case .inFlight: "Working"
		case .backgroundWork: "Background work"
		case .waitingForYou: "Waiting for you"
		case .stale: "Stalled"
		}
	}

	/// True while something runs for the session (a turn or background work).
	public var isWorking: Bool { self == .inFlight || self == .backgroundWork }

	/// The phase from what the session list alone knows: the hosted session's activity, the owner's last listed
	/// status and the pending ask. `SessionStatusMonitor` refines it for live sessions.
	public init(_ summary: SessionSummary, activity: SessionActivity, now: Date = .now) {
		if activity.needsAttention || summary.waitsOnAsk(activity: activity, now: now) || summary.owner?.status == "waiting" {
			self = .waitingForYou
		} else if activity.isBusy || summary.isLiveAndWorking {
			self = .inFlight
		} else {
			self = summary.owner == nil ? .inactive : .idle
		}
	}
}

extension SessionSummary {
	/// Another process owns the session and isn't waiting for its next prompt. The CLI's live records say
	/// `busy`, `idle`, `waiting` or `shell` (idle with a background shell); idle counts as paused, waiting as needing you,
	/// and busy, shell or a missing or unrecognised status as working (the process is alive and we can't tell).
	public var isLiveAndWorking: Bool {
		guard let owner else { return false }
		return owner.status != "idle" && owner.status != "waiting"
	}

	/// An unanswered turn-ending ask on a session nothing is running, recent enough to still matter, neither archived
	/// in the desktop app nor hidden in QuadNode. Every needs-you rule from a pending ask (phase, board column, Needs You collection, Dock
	/// badge) goes through here.
	public func waitsOnAsk(activity: SessionActivity, now: Date = .now) -> Bool {
		pendingAsk != nil && !isArchived && !isHidden && !activity.isBusy && !isLiveAndWorking && modified >= now - SessionBoard.activeWindow
	}
}
