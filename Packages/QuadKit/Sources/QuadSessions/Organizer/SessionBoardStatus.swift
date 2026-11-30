import Foundation

/// What QuadNode's own chat for a session is doing (the UI fills it from `ChatModel`; `.idle` when there's no chat).
public struct SessionActivity: Sendable, Hashable {
	/// A turn is running in a QuadNode chat.
	public var isBusy: Bool
	/// The chat waits on the user: a pending approval or a prompt a hook (e.g. the conversation guard) blocked.
	public var needsAttention: Bool

	public init(isBusy: Bool = false, needsAttention: Bool = false) {
		self.isBusy = isBusy
		self.needsAttention = needsAttention
	}

	public static let idle = SessionActivity()
}

/// A session's column on the status board. First match wins: done, needs you, running, paused.
public enum SessionBoardStatus: String, Sendable, Hashable, CaseIterable, Identifiable {
	case needsYou, running, paused, done

	public init(_ summary: SessionSummary, metadata: SessionMetadata, activity: SessionActivity) {
		if metadata.isDone {
			self = .done
		} else if activity.needsAttention {
			self = .needsYou
		} else if activity.isBusy || summary.isLiveAndWorking {
			self = .running
		} else {
			self = .paused
		}
	}

	public var id: String { rawValue }

	public var displayName: String {
		switch self {
		case .needsYou: "Needs You"
		case .running: "Running"
		case .paused: "Paused"
		case .done: "Done"
		}
	}

	public var symbolName: String {
		switch self {
		case .needsYou: "exclamationmark.bubble"
		case .running: "play.circle"
		case .paused: "pause.circle"
		case .done: "checkmark.circle"
		}
	}
}

extension SessionSummary {
	/// Another process owns the session and isn't waiting for its next prompt. The CLI's live records say
	/// `"busy"` or `"idle"`; an idle owner counts as paused, and a missing or unrecognised status as working
	/// (the process is alive and we can't tell).
	public var isLiveAndWorking: Bool {
		guard let owner else { return false }
		return owner.status != "idle"
	}
}
