import Foundation

/// A saved-search style collection in the sidebar.
public enum SmartCollection: Sendable, Hashable, Identifiable {
	case active, needsYou, running, today, thisWeek, expensive, tagged(String), pinned, done

	/// The fixed collections, in sidebar order (tag collections come from `SessionMetadataStore.allTags`).
	public static let builtIn: [SmartCollection] = [.active, .needsYou, .running, .today, .thisWeek, .expensive, .pinned, .done]
	/// `.expensive`: cost above this many dollars.
	public static let expensiveThreshold = 1.0

	public var id: String {
		switch self {
		case .tagged(let tag): "tag:\(tag)"
		default: displayName
		}
	}

	public var displayName: String {
		switch self {
		case .active: "Active"
		case .needsYou: "Needs You"
		case .running: "Running"
		case .today: "Today"
		case .thisWeek: "Last 7 Days"
		case .expensive: "Expensive"
		case .tagged(let tag): tag
		case .pinned: "Pinned"
		case .done: "Done"
		}
	}

	public var symbolName: String {
		switch self {
		case .active: "tray"
		case .needsYou: SessionBoardStatus.needsYou.symbolName
		case .running: SessionBoardStatus.running.symbolName
		case .today: "sun.max"
		case .thisWeek: "calendar"
		case .expensive: "dollarsign.circle"
		case .tagged: "tag"
		case .pinned: "pin"
		case .done: SessionBoardStatus.done.symbolName
		}
	}

	/// `.active` is every session not archived in the desktop app. `.today` is the calendar day of `now`; `.thisWeek` is the rolling 7 days before `now`.
	public func matches(_ session: SessionSummary, metadata: SessionMetadata, activity: SessionActivity, now: Date = .now, calendar: Calendar = .current) -> Bool {
		switch self {
		case .active: !session.isArchived
		case .needsYou: SessionBoardStatus(session, metadata: metadata, activity: activity, now: now) == .needsYou
		case .running: SessionBoardStatus(session, metadata: metadata, activity: activity, now: now) == .running
		case .today: calendar.isDate(session.modified, inSameDayAs: now)
		case .thisWeek: session.modified >= now - 7 * 86_400
		case .expensive: (session.costUSD ?? 0) > Self.expensiveThreshold
		case .tagged(let tag): metadata.tags.contains(tag)
		case .pinned: metadata.isPinned
		case .done: metadata.isDone
		}
	}
}
