import Foundation
import QuadSessions

/// A board card's reason line: why the card is in its lane, then the lane timer. Needs You: the attention reason
/// ("Approve Write and 1 more"), else what its app waits for; Running: what it's doing (and "Stalled" or "Background"
/// when that's the case); Unresolved: what's unresolved ("Uncommitted changes and 2 unpushed commits"); Paused: only
/// something worth saying (crashed, stalled, an unanswered ask, Remote Control linked); Done: nothing.
/// Pure, so the wording is testable.
struct BoardCardReason {
	var text: String?
	/// The lane timer ("14m") on Needs You and Running cards, when its start is known.
	var timer: String?

	var isEmpty: Bool { text == nil && timer == nil }

	/// `attention`: `Workspace.attentionReason(for:)`, why a hosted session waits or the agent's unanswered ask.
	init(lane: SessionBoardStatus, status: SessionProcessStatus, attention: String?, resolution: SessionResolution, now: Date) {
		timer = status.laneTimer(in: lane).map { StatusText.laneTimer($0, now: now) }
		switch lane {
		case .needsYou: text = attention ?? StatusText.waiting(status) ?? StatusText.waitingKind(status)?.capitalizedFirst
		case .running: text = Self.phaseAndActivity(status, in: lane, now: now)
		case .unresolved: text = Self.unresolved(resolution)
		case .paused: text = attention ?? Self.phaseAndActivity(status, in: lane, now: now)
		case .done: text = nil
		}
	}

	/// The phase the lane doesn't already say (`StatusText.boardPhase`) and the activity line, joined.
	static func phaseAndActivity(_ status: SessionProcessStatus, in lane: SessionBoardStatus, now: Date) -> String? {
		let parts = [StatusText.boardPhase(status, in: lane, now: now), StatusText.activity(status, now: now)].compactMap { $0 }
		return parts.isEmpty ? nil : parts.joined(separator: " · ")
	}

	/// `SessionResolution.reason(in:)` without its "Unresolved: " lead (the lane says it): "Still running",
	/// "Uncommitted changes", "Uncommitted changes and 2 unpushed commits".
	static func unresolved(_ resolution: SessionResolution) -> String? {
		guard let reason = resolution.reason(in: nil) else { return nil }
		let lead = "Unresolved: "
		return (reason.hasPrefix(lead) ? String(reason.dropFirst(lead.count)) : reason).capitalizedFirst
	}
}
